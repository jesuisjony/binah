import argparse
import json
import re
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from pathlib import Path

from dispatch.dispatch import Gh, GhError, m

FLEET = Path(__file__).resolve().parent
WAITING = ("blocked", "stuck", "waiting-external", "needs-jhonny", "needs-expert", "paused")
FIELDS = "number,title,url,labels,"
gh = Gh()


def verdict(checks):
    results = {(c.get("conclusion") or c.get("state") or "pending").lower() for c in checks}
    if results - {"success", "skipped", "neutral", "pending", "expected"}:
        return "red"
    if results & {"pending", "expected"}:
        return "pending"
    return "green" if "success" in results else "unknown"


def main_ci(repo, branch):
    runs = gh.json("run", "list", "-R", repo, "--branch", branch,
                   "--event", "push", "--status", "completed", "--limit", "100", "--json", "workflowDatabaseId,workflowName,status,conclusion")
    latest = {}
    for run in runs:
        if run["status"] == "completed":
            latest.setdefault(run.get("workflowDatabaseId", run["workflowName"]), run)
    return verdict(latest.values())


def failing_scheduled(repo, branch):
    runs = []
    for event in ("schedule", "workflow_dispatch"):
        runs.extend(gh.json("run", "list", "-R", repo, "--branch", branch, "--event", event,
                            "--status", "completed", "--limit", "1000", "--json",
                            "workflowDatabaseId,workflowName,createdAt,databaseId,conclusion,url"))
    workflows = {}
    for run in sorted(runs, key=lambda r: (r["createdAt"], r["databaseId"]), reverse=True):
        workflows.setdefault(run["workflowDatabaseId"], []).append(run)
    return [dict(repo=repo.split("/")[1], workflow=history[0]["workflowName"], url=history[0]["url"])
            for history in workflows.values()
            if len(history) >= 2 and all(run["conclusion"] == "failure" for run in history[:2])]


def item(row):
    return dict(number=row["number"], title=row["title"], url=row["url"],
                labels=[label["name"] for label in row["labels"]])


def pull_request(row, age):
    pr = item(row)
    ci = verdict(row["statusCheckRollup"] or [])
    auto = row["autoMergeRequest"] is not None
    return dict(pr, ci=ci, draft=row["isDraft"], auto_merge=auto, age_hours=int(age.total_seconds() // 3600),
                green_no_automerge=ci == "green" and not auto, release="autorelease: pending" in pr["labels"])


def unblocked(repo, body):
    section = re.search(r"(?ims)^## Blocked by[ \t]*\n(.*?)(?=^## |\Z)", body)
    refs = re.findall(r"\b([\w.-]+/[\w.-]+)#(\d+)|(?<!\w)#(\d+)", section[1]) if section else []
    return bool(refs) and all(gh.json("issue", "view", num or local, "-R", slug or repo,
                                      "--json", "state")["state"] == "CLOSED" for slug, num, local in refs)


def issue(repo, row, linked):
    data = item(row)
    labels = data["labels"]
    wait = next((s for s in WAITING if s in labels), None)
    state = "ready" if "ready" in labels else "open"
    if linked:
        state = "waiting-ci" if any(p["ci"] == "pending" for p in linked) else "in-progress"
    body = row["body"].replace("\r\n", "\n")
    headings = {line.strip().lower() for line in body.splitlines()}
    templated = bool(set(m.PRIORITIES).intersection(labels)) and {"## acceptance criteria", "## verify"} <= headings
    handoff = next((c["body"].splitlines()[0] for c in reversed(row["comments"])
                    if c["body"].startswith("Handoff:")), None)
    return dict(data, state=wait or state, launch=not wait and state == "ready",
                unblocked=wait in ("blocked", "stuck") and unblocked(repo, body),
                untemplated=not templated, handoff=handoff, linked_prs=[p["number"] for p in linked])


def references(row, field, name):
    return {ref["number"] for ref in row[field] if ref.get("repository", {}).get("name", name) == name}


def api_rows(path):
    for page in gh.json("api", path, "--paginate", "--slurp"):
        yield from page


def deployment(repo, commit):
    if not commit:
        return dict(deployed=None)
    path = f"repos/{repo}/deployments"
    try:
        for deploy in api_rows(f"{path}?sha={commit['oid']}"):
            for status in api_rows(f"{path}/{deploy['id']}/statuses"):
                if status["state"] == "success":
                    return dict(deployed=True, deployment_url=status["url"])
    except GhError:
        return dict(deployed=None)
    return dict(deployed=False)


def snapshot(name, now, guarded):
    repo = f"jesuisjony/{name}"
    since = (now - timedelta(days=1)).strftime("%Y-%m-%dT%H:%M:%SZ")
    try:
        branch = gh.default_branch(repo)
        ci = main_ci(repo, branch)
        pulls = gh.json("pr", "list", "-R", repo, "--state", "open", "--limit", "500", "--json",
                        FIELDS + "isDraft,autoMergeRequest,createdAt,statusCheckRollup,closingIssuesReferences")
        by_issue = {}
        prs = {}
        stale = []
        for pull in pulls:
            number = pull["number"]
            age = now - datetime.fromisoformat(pull["createdAt"].replace("Z", "+00:00"))
            pr = pull_request(pull, age)
            prs[number] = pr
            if pr["green_no_automerge"] and not pr["draft"] and age > timedelta(days=1):
                stale.append(pr)
            for n in references(pull, "closingIssuesReferences", name):
                by_issue.setdefault(n, set()).add(number)
        rows = gh.json("issue", "list", "-R", repo, "--state", "open", "--limit", "500", "--json",
                       FIELDS + "body,comments,closedByPullRequestsReferences")
        issues = []
        for row in rows:
            refs = references(row, "closedByPullRequestsReferences", name)
            refs.update(by_issue.get(row["number"], ()))
            issues.append(issue(repo, row, [prs[n] for n in sorted(refs) if n in prs]))
        merged = gh.json("pr", "list", "-R", repo, "--state", "merged", "--search", f"merged:>={since}",
                         "--limit", "500", "--json", "number,title,url,mergedAt,mergeCommit")
        for row in merged:
            row.update(deployment(repo, row["mergeCommit"]))
        needs = [i for i in issues if "needs-jhonny" in i["labels"]]
        needs.extend(p for p in prs.values() if p["ci"] == "green" and guarded.intersection(p["labels"]))
        return dict(name=name, main_ci=ci, issues=issues, open_prs=list(prs.values()),
                    stale_green_prs=stale, failing_scheduled=failing_scheduled(repo, branch),
                    failing_prs=[p for p in prs.values() if p["ci"] == "red"], merged=merged, needs_jhonny=needs)
    except (GhError, ValueError, KeyError, TypeError) as error:
        return dict(name=name, error=str(error))


def markdown(repo):
    print(f"## {repo['name']}")
    if "error" in repo:
        print("Unreadable", repo["error"])
        return
    print("Main CI", repo["main_ci"])
    for field, title in [("issues", "Issues"), ("open_prs", "Open PRs"), ("failing_prs", "Failing PRs"),
                         ("stale_green_prs", "Stale green PRs"), ("failing_scheduled", "Failing scheduled workflows"),
                         ("merged", "Merged in 24h"), ("needs_jhonny", "Needs Jhonny")]:
        print(f"### {title} ({len(repo[field])})")
        for row in repo[field]:
            if field == "failing_scheduled":
                print(f"- [{row['workflow']}]({row['url']})")
                continue
            details = [row[key] for key in ("state", "ci", "mergedAt") if key in row]
            if field == "merged":
                if row["deployed"]:
                    details.append(f"[deployed]({row['deployment_url']})")
                else:
                    details.append("deploy status unknown" if row["deployed"] is None else "no deploy record")
            if field in ("open_prs", "failing_prs", "stale_green_prs"):
                details.extend([f"{row['age_hours']}h", "auto-merge " + ("on" if row["auto_merge"] else "off")])
            details.extend(k for k in ("launch", "unblocked", "untemplated", "draft", "release", "green_no_automerge")
                           if row.get(k))
            if row.get("handoff"):
                details.append(row["handoff"])
            print(f"- [#{row['number']}]({row['url']}) {row['title']} · {', '.join(details)}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    names = re.findall(r"^\| ([a-z0-9_.-]+) \|", (FLEET / "REPOS.md").read_text(), re.M)
    policy = FLEET.parent / "policy/guarded-labels"
    guarded = set(policy.read_text().splitlines()) if policy.exists() else set()
    now = datetime.now(timezone.utc)
    with ThreadPoolExecutor(max_workers=4) as pool:
        repos = list(pool.map(lambda name: snapshot(name, now, guarded), names))
    if args.json:
        merged = [dict(row, repo=repo["name"]) for repo in repos for row in repo.get("merged", [])]
        print(json.dumps({"repos": repos, "merged": merged}))
    else:
        for repo in repos:
            markdown(repo)
