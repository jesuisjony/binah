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

if command not in ("repo view", "run list", "issue list", "issue view", "pr list"):
    with open(os.environ["GH_UNEXPECTED"], "a") as log:
        print(args, file=log)
    sys.exit(2)
if "jesuisjony/fomo" in args:
    sys.exit("access denied")
if command == "repo view":
    result = {"defaultBranchRef": {"name": "trunk"}}
elif "jesuisjony/davar" in args and command == "run list":
    result = [dict(workflowName="ci", status="completed", conclusion=state, createdAt=ago(i))
              for i, state in enumerate(["success", "failure"])]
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
    assert "merged:>=" in args
    result = [item(7, mergedAt=ago(1))]
else:
    result = [item(5, "autorelease: pending", "guarded", isDraft=False, autoMergeRequest=None, createdAt=ago(80),
                   closingIssuesReferences=[], statusCheckRollup=[dict(status="COMPLETED", conclusion="SUCCESS")]),
              item(6, isDraft=True, autoMergeRequest=None, createdAt=ago(1),
                   closingIssuesReferences=[{"number": 4}], statusCheckRollup=[dict(status="IN_PROGRESS", conclusion=None)])]
print(json.dumps(result))
GH
chmod +x "$tmp/gh"

mkdir "$tmp/fleet" "$tmp/policy"
cp fleet/status.{sh,py} "$tmp/fleet/"
ln -s "$PWD/fleet/dispatch" "$tmp/fleet/dispatch"
printf '| %s | Example |\n' davar binah fomo >"$tmp/fleet/REPOS.md"
echo 'guarded' >"$tmp/policy/guarded-labels"
"$tmp/fleet/status.sh" --json >"$tmp/status"
jq -e '
  def issue($n): first(.issues[] | select(.number == $n)) // error("missing issue");
  ([.repos[].name] == ["davar", "binah", "fomo"]) and
  any(.repos[]; .name == "davar" and .main_ci == "green") and
  any(.repos[]; .name == "fomo" and (.error | length > 0)) and
  any(.repos[]; .name == "binah" and .main_ci == "red" and
    (issue(1) | .launch and .untemplated == false and .handoff == "Handoff: done") and
    (issue(2) | .launch == false and .unblocked and .untemplated) and
    (issue(3) | .launch == false) and ([.needs_jhonny[].number] | sort == [3, 5]) and
    (issue(4) | .launch == false and .state == "waiting-ci") and
    (issue(8) | .unblocked == false) and
    any(.open_prs[]; .number == 5 and .green_no_automerge and .release and .age_hours >= 79) and
    any(.open_prs[]; .number == 6 and .ci == "pending" and .green_no_automerge == false) and
    .merged[0].number == 7)
' "$tmp/status"
fleet/status.sh >"$tmp/summary"
grep -q 'fomo' "$tmp/summary"
grep -q 'Handoff: done' "$tmp/summary"
[[ ! -s "$GH_UNEXPECTED" ]]
