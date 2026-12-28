#!/usr/bin/env bash
set -euo pipefail

fleet=$HOME/fleet

detached_state() {
  local slug=jesuisjony/$1 issue=$2 state
  state=$(gh issue view "$issue" -R "$slug" --json state | jq -er '.state') || return 1
  gh api --paginate "repos/$slug/pulls?state=all&per_page=100" |
    jq -ser --arg issue "$issue" --arg slug "$slug" --arg state "$state" '
      if length == 0 then error("missing PR list") end |
      [ .[][] |
        (.title + "\n" + (.body // "")) as $text |
        select(
          (.head.repo.full_name == $slug and .head.ref == "feat/issue-\($issue)") or
          (.state == "open" and ($text | test("#\($issue)\\b|github.com/\($slug)/issues/\($issue)\\b"; "i"))) or
          ($text | test("\\b(refs?|close[sd]?|fix(es|ed)?|resolve[sd]?)\\s+#\($issue)\\b"; "i"))
        ) | .state
      ] |
      if index("open") then "OPEN"
      elif $state == "CLOSED" or index("closed") then "CLOSED"
      else "MISSING" end'
}

pr_state() {
  local repo=$1 tree=$2 branch head
  branch=$(git -C "$tree" branch --show-current) || return 1
  if [[ -z $branch ]]; then
    [[ -n ${3:-} ]] || return 1
    detached_state "$repo" "$3"
    return
  fi
  head=$(git -C "$tree" rev-parse HEAD) || return 1
  gh pr list -R "jesuisjony/$repo" --head "$branch" --state all \
    --json state,isDraft,headRefOid,isCrossRepository |
    jq -r --arg head "$head" '
      map(select(.isCrossRepository == false)) |
      (map(select(.state == "OPEN"))[0] // .[0]) |
      if .headRefOid != $head then "MISSING"
      elif .state == "OPEN" and .isDraft then "DRAFT"
      else .state end'
}

if [[ $# == 1 && $1 == --prune ]]; then
  for tree in "$fleet"/wt/*-*; do
    [[ -f $tree/.git && ! -L $tree ]] || continue
    name=${tree##*/}
    [[ $name =~ ^([a-zA-Z0-9_][a-zA-Z0-9_.-]*)-[1-9][0-9]*$ ]] || continue
    repo=${BASH_REMATCH[1]}
    bare=$fleet/$repo.git
    if ! status=$(git -C "$tree" status --short --untracked-files=all); then
      reason="status failed"
    elif [[ -n $status ]]; then
      reason=dirty
    elif ! state=$(pr_state "$repo" "$tree" "${name##*-}"); then
      reason="lookup failed"
    elif [[ $state == MERGED || $state == CLOSED ]]; then
      git -C "$bare" worktree remove "$tree"
      git -C "$bare" worktree prune
      continue
    elif [[ $state == OPEN ]]; then
      reason="open PR"
    elif [[ $state == DRAFT ]]; then
      reason="draft PR"
    else
      reason="no linked PR"
    fi
    echo "skip $name: $reason"
  done
  exit 0
fi

draft=false
if [[ ${1:-} == --draft ]]; then
  draft=true
  shift
fi

if [[ $# != 2 || ! $1 =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ || ! $2 =~ ^[1-9][0-9]*$ ]]; then
  echo 'usage: fleet/run.sh [--draft] <repo> <N> | --prune' >&2
  exit 2
fi

repo=$1
issue=$2
slug=jesuisjony/$repo
bare=$fleet/$repo.git
tree=$fleet/wt/$repo-$issue
branch=feat/issue-$issue

report_failure() {
  if (( $? != 0 )); then
    gh issue comment "$issue" -R "$slug" --body "$reason" || true
    gh issue edit "$issue" -R "$slug" --add-label stuck
  fi
}

reason="Could not prepare the issue worktree."
trap report_failure EXIT
if ! command -v codex >/dev/null; then
  reason="Preflight failed: codex is not installed or not on PATH."
  exit 1
fi
if [[ ! -r $HOME/.agents/skills/poteto-mode/SKILL.md ]]; then
  reason="Preflight failed: ~/.agents/skills/poteto-mode/SKILL.md is not readable."
  exit 1
fi

mkdir -p "$fleet/wt" "$fleet/logs"
if [[ ! -d $bare ]]; then
  git clone --bare "https://github.com/$slug.git" "$bare"
fi
git -C "$bare" config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'
git -C "$bare" fetch origin
if [[ ! -e $tree ]]; then
  if git -C "$bare" show-ref --verify --quiet "refs/heads/$branch"; then
    git -C "$bare" worktree add "$tree" "$branch"
  elif git -C "$bare" show-ref --verify --quiet "refs/remotes/origin/$branch"; then
    git -C "$bare" worktree add -b "$branch" "$tree" "origin/$branch"
  else
    git -C "$bare" worktree add --no-track -b "$branch" "$tree" origin/main
  fi
fi
cd "$tree"
[[ -f .git && $(git rev-parse --path-format=absolute --git-common-dir) -ef $bare ]]
branch=$(git symbolic-ref --short HEAD)
pr_instruction="Open a ready PR and enable squash auto-merge."
if [[ $draft == true ]]; then
  pr_instruction="Open a draft PR and leave auto-merge disabled."
fi
prompt="Read pstack's ~/.agents/skills/poteto-mode/SKILL.md and use poteto-mode to work on $slug#$issue. Use the checked-out branch $branch. $pr_instruction
Use Refs #$issue for partial, blocked, or unverified work and whenever closure is prohibited. Use Closes #$issue only after verifying every acceptance criterion and only if the issue permits closure. Apply this to new and existing PR descriptions.
List unmet criteria and remaining blockers in the handoff. If blocked, start your final response with BLOCKED.
Keep a running list of taste or design decisions the issue did not specify and the alternatives you considered.
End by posting an issue comment that starts with Handoff: and summarizes done, evidence, next, and blockers in a few lines. Under the heading 'Decisions not in the issue', list those choices and alternatives so durable decisions can move into fleet/DECISIONS.md. If there were none, say so. Include no amounts, wallets, or secrets."
status=$(git status --short)
commits=$(git log origin/main..)
if [[ -n $status || -n $commits ]]; then
  prompt+="
This branch already has work in progress ($status and $commits). Continue it; don't start over."
fi

log=$(mktemp "$fleet/logs/$repo-$issue.XXXXXX")
printf 'Codex log: %s\n' "$log"
code=0
report=$(codex exec -m gpt-6.3-astra -c model_reasoning_effort="low" -s danger-full-access "$prompt" 2>"$log") || code=$?
printf '%s\n' "$report" >>"$log"
if (( code != 0 )); then
  reason="Codex exited with status $code."
  exit "$code"
fi
if reason=$(grep -Eim1 '^[[:space:]*#]*blocked([[:space:][:punct:]]|$)' <<<"$report"); then
  exit 1
fi
reason="Could not verify the pull request on GitHub."
state=$(pr_state "$repo" "$tree")
if [[ $draft == true && $state == DRAFT ]]; then
  exit 0
fi
if [[ $state != OPEN && $state != MERGED ]]; then
  reason="No ready or merged pull request matches the current commit."
  if [[ $draft == true ]]; then
    reason="No open or merged pull request matches the current commit."
  fi
  exit 1
fi
