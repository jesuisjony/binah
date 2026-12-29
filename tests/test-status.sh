#!/usr/bin/env bash
set -euo pipefail

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export PATH="$tmp:$PATH" GH_UNEXPECTED="$tmp/unexpected"

cat >"$tmp/gh" <<'GH'
#!/usr/bin/env python3
import json
import os
import sys
from datetime import datetime, timedelta, timezone

command = " ".join(sys.argv[1:3])
args = " ".join(sys.argv[1:])
now = datetime.now(timezone.utc)

def ago(hours):
    return (now - timedelta(hours=hours)).strftime("%Y-%m-%dT%H:%M:%SZ")

def item(number, *labels, **fields):
    return dict(number=number, title=f"Item {number}", url=f"https://example.org/{number}",
                labels=[dict(name=name) for name in labels], **fields)

if command.startswith("api repos/jesuisjony/binah/deployments"):
    assert "--paginate" in sys.argv and "--slurp" in sys.argv
    responses = {
        "?sha=abc": [[{"id": 1}], [{"id": 2}]],
        "?sha=def": [[{"id": 1}]],
        "?sha=ghi": [[]],
        "/1/statuses": [[{"state": "failure"}]],
        "/2/statuses": [[{"state": "inactive"}], [{"state": "success", "url": "https://example.org/status"}]],
    }
    path = sys.argv[2].split("deployments")[1]
    if path == "?sha=jkl":
        sys.exit("access denied")
    print(json.dumps(responses[path]))
    sys.exit()
if command not in ("repo view", "run list", "issue list", "issue view", "pr list"):
    with open(os.environ["GH_UNEXPECTED"], "a") as log:
        print(args, file=log)
    sys.exit(2)
if "jesuisjony/fomo" in args:
    sys.exit("access denied")
if command == "repo view":
    result = {"defaultBranchRef": {"name": "trunk"}}
elif command == "run list" and "--event push" not in args:
    assert "--branch trunk" in args and "--status completed" in args
    event = sys.argv[sys.argv.index("--event") + 1]
    runs = {
        "schedule": [(1, "Weekly", 2, "failure"), (2, "Recovered", 3, "failure"),
                     (3, "Once", 4, "failure"), (2, "Recovered", 5, "failure")],
        "workflow_dispatch": [(2, "Recovered", 0, "success"), (1, "Weekly", 1, "failure")],
    }
    result = [dict(workflowDatabaseId=n, workflowName=name, status="completed", conclusion=state,
                   databaseId=10-i, createdAt=ago(i), url=f"https://example.org/run/{i}")
              for n, name, i, state in runs[event]] if "jesuisjony/binah" in args else []
elif "jesuisjony/davar" in args and command == "run list":
    result = [dict(workflowName="ci", status="completed", conclusion=state, createdAt=ago(i))
              for i, state in enumerate(["success", "failure"])]
elif "jesuisjony/whale" in args and command == "pr list" and "--state open" in args:
    result = [item(15, "autorelease: pending", isDraft=False, autoMergeRequest=None, createdAt=ago(2),
                   closingIssuesReferences=[], statusCheckRollup=[dict(conclusion="SUCCESS")])]
elif "jesuisjony/binah" not in args:
    result = []
elif command == "run list":
    assert "--branch trunk" in args and "--event push" in args
    result = [dict(workflowName=name, status=status, conclusion=conclusion, createdAt=ago(i))
              for i, (name, status, conclusion) in enumerate([
                  ("ci", "completed", "success"), ("lint", "in_progress", None),
                  ("lint", "completed", "failure"), ("lint", "completed", "success")])]
elif command == "issue list":
    comments = [dict(createdAt=ago(i), body=body) for i, body in
                [(3, "Handoff: old"), (2, "Handoff: done\nEvidence"), (1, "Other")]]
    result = [item(1, "ready", "p1", body="## Acceptance criteria\n## Verify", comments=comments),
              item(2, "blocked", "ready", body="## Blocked by\n- #9\n## Notes\n#10"),
              item(3, "needs-jhonny", "ready"), item(4, "ready", closedByPullRequestsReferences=[{"number": 6}]),
              item(8, "stuck", body="## Blocked by\n- #9\n- #10")]
    for issue in result:
        issue.setdefault("comments", [])
        issue.setdefault("closedByPullRequestsReferences", [])
        issue.setdefault("body", "")
elif command == "issue view":
    result = {"state": "CLOSED" if "9" in sys.argv else "OPEN"}
elif "--state merged" in args:
    assert "merged:>=" in args and "mergeCommit" in args
    result = [item(n, mergedAt=ago(1), mergeCommit={"oid": sha})
              for n, sha in enumerate(["abc", "def", "ghi", "jkl"], 7)]
else:
    result = [item(5, "autorelease: pending", "guarded", isDraft=False, autoMergeRequest=None, createdAt=ago(80),
                   closingIssuesReferences=[], statusCheckRollup=[dict(status="COMPLETED", conclusion="SUCCESS")]),
              item(6, isDraft=True, autoMergeRequest=None, createdAt=ago(1),
                   closingIssuesReferences=[{"number": 4}], statusCheckRollup=[dict(status="IN_PROGRESS", conclusion=None)]),
              item(11, isDraft=False, autoMergeRequest=None, createdAt=ago(40),
                   closingIssuesReferences=[], statusCheckRollup=[dict(status="COMPLETED", conclusion="FAILURE")])]
    green = dict(result[0], labels=[])
    for n, fields in [(12, dict(isDraft=True)), (13, dict(autoMergeRequest={})), (14, dict(createdAt=ago(23)))]:
        result.append(dict(green, number=n, **fields))
    labels = ["needs-jhonny", "blocked", "stuck", "waiting-external", "needs-expert", "paused", "on-hold"]
    for n, label in enumerate(labels, 16):
        result.append(item(n, label, isDraft=False, autoMergeRequest=None, createdAt=ago(1),
                           closingIssuesReferences=[], statusCheckRollup=[dict(conclusion="SUCCESS")]))
print(json.dumps(result))
GH
chmod +x "$tmp/gh"

mkdir "$tmp/fleet" "$tmp/policy"
cp fleet/status.{sh,py} "$tmp/fleet/"
ln -s "$PWD/fleet/dispatch" "$tmp/fleet/dispatch"
printf '| %s | Example |\n' davar binah whale fomo >"$tmp/fleet/REPOS.md"
echo 'guarded' >"$tmp/policy/guarded-labels"
"$tmp/fleet/status.sh" --json >"$tmp/status"
jq -e '
  def issue($n): first(.issues[] | select(.number == $n)) // error("missing issue");
  ([.repos[].name] == ["davar", "binah", "whale", "fomo"]) and
  any(.repos[]; .name == "whale" and any(.open_prs[]; .release and .green_no_automerge)) and
  ([.merged[] | select(.repo == "binah") | .deployed] == [true, false, false, null]) and
  any(.repos[]; .name == "davar" and .main_ci == "green" and .failing_prs == []) and
  any(.repos[]; .name == "fomo" and (.error | length > 0)) and
  any(.repos[]; .name == "binah" and .main_ci == "red" and
    (issue(1) | .launch and .untemplated == false and .handoff == "Handoff: done") and
    (issue(2) | .launch == false and .unblocked and .untemplated) and
    (issue(3) | .launch == false) and ([.needs_jhonny[].number] | sort == [3, 5, 16]) and
    (issue(4) | .launch == false and .state == "waiting-ci") and
    (issue(8) | .unblocked == false) and
    any(.open_prs[]; .number == 5 and .green_no_automerge and .release and .age_hours >= 79) and
    any(.open_prs[]; .number == 6 and .ci == "pending" and .green_no_automerge == false) and
    ([.stale_green_prs[].number] == [5]) and
    (.stale_green_prs[0] | .title == "Item 5" and .url == "https://example.org/5" and .age_hours >= 79) and
    (.failing_scheduled == [{repo:"binah", workflow:"Weekly", url:"https://example.org/run/1"}]) and
    ([.failing_prs[].number] == [11]) and
    (.failing_prs == [.open_prs[] | select(.ci == "red")]) and
    .merged[0].number == 7 and .merged[0].deployment_url == "https://example.org/status" and
    ([.merged[].deployed] == [true, false, false, null]))
' "$tmp/status"
"$tmp/fleet/status.sh" >"$tmp/summary"
grep -A1 '^### Stale green PRs (1)$' "$tmp/summary" | grep -q 'Item 5 .*green'
grep -A1 '^### Failing scheduled workflows (1)$' "$tmp/summary" | grep -q 'Weekly.*https://example.org/run/1'
grep -A1 '^### Failing PRs (1)$' "$tmp/summary" | grep -q 'Item 11 .*red'
grep -q 'Item 7 .*\[deployed\](https://example.org/status)' "$tmp/summary"
grep -q 'Item 8 .*no deploy record' "$tmp/summary"
grep -q 'Item 9 .*no deploy record' "$tmp/summary"
grep -q 'Item 10 .*deploy status unknown' "$tmp/summary"
grep -q 'fomo' "$tmp/summary"
grep -q 'Handoff: done' "$tmp/summary"
[[ ! -s "$GH_UNEXPECTED" ]]
