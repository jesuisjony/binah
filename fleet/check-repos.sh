#!/usr/bin/env bash
set -euo pipefail

owner=jesuisjony
fleet=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
check='verify / verify'

declare -A fixes=(
  [read]='check gh auth and the repo name'
  [label]='fleet/dispatch/sync-labels --apply'
  [work]='copy .github/ISSUE_TEMPLATE/work.md from binah'
  [verify]="add scripts/verify.sh that runs the repo's checks"
  [ci]='copy fleet/templates/ci.yml to .github/workflows/ci.yml'
  [public-text]='copy fleet/templates/scan-public-text.yml to .github/workflows/scan-public-text.yml'
  [settings]='fleet/setup-repo-settings.sh --apply'
)

for arg in "$@"; do
  if [[ $arg == -* ]]; then
    printf 'usage: fleet/check-repos.sh [repo...]\n' >&2
    exit 2
  fi
done

if (($#)); then
  repos=("$@")
else
  list=$(awk -F'|' '/^\|/ { gsub(/ /, "", $2); if ($2 != "Repo" && $2 !~ /^-+$/) print $2 }' "$fleet/REPOS.md")
  mapfile -t repos <<<"$list"
fi
list=$(jq -r '.[].name' "$fleet/labels.json")
mapfile -t labels <<<"$list"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
gaps=0

gap() {
  printf '%s: %s; fix: %s\n' "$1" "$3" "${fixes[$2]}"
  gaps=$((gaps + 1))
}

fetch() {
  local repo=$1 path=$2
  for _ in 1 2 3; do
    if gh api "${@:3}" "repos/$owner/$repo${path:+/$path}" >"$tmp/body" 2>"$tmp/err"; then
      return 0
    fi
    if grep -q 'HTTP 404' "$tmp/err"; then
      : >"$tmp/body"
      return 0
    fi
  done
  gap "$repo" read "cannot read ${path:-the repo}"
  return 1
}

check_repo() {
  local repo=$1 before=$gaps gate public_text names label ci
  gate='uses: jesuisjony/binah/.github/workflows/gate.yml@'
  public_text='uses: jesuisjony/binah/.github/workflows/public-text.yml@'
  if [[ $repo == binah ]]; then
    public_text='uses: ./.github/workflows/public-text.yml'
    gate='uses: ./.github/workflows/gate.yml'
  fi

  fetch "$repo" '' || return 0
  if [[ ! -s $tmp/body ]]; then
    gap "$repo" read 'cannot read the repo'
    return 0
  fi
  if ! jq -e '.allow_auto_merge and .allow_squash_merge' "$tmp/body" >/dev/null; then
    gap "$repo" settings 'missing squash auto-merge'
  fi

  if fetch "$repo" labels --paginate; then
    names=$(jq -r '.[].name' "$tmp/body")
    for label in "${labels[@]}"; do
      grep -qxF -- "$label" <<<"$names" || gap "$repo" label "missing label $label"
    done
  fi

  if fetch "$repo" contents/.github/ISSUE_TEMPLATE/work.md && [[ ! -s $tmp/body ]]; then
    gap "$repo" work 'missing .github/ISSUE_TEMPLATE/work.md'
  fi
  if fetch "$repo" contents/scripts/verify.sh && [[ ! -s $tmp/body ]]; then
    gap "$repo" verify 'missing scripts/verify.sh'
  fi
  if fetch "$repo" contents/.github/workflows/ci.yml; then
    ci=$(jq -r '.content // ""' "$tmp/body" | base64 -d)
    [[ $ci == *"$gate"* ]] || gap "$repo" ci 'missing ci.yml calling gate.yml'
  fi
  if fetch "$repo" contents/.github/workflows/scan-public-text.yml; then
    ci=$(jq -r '.content // ""' "$tmp/body" | base64 -d)
    [[ $ci == *"$public_text"* ]] || gap "$repo" public-text 'missing scan-public-text.yml calling public-text.yml'
  fi
  if fetch "$repo" rules/branches/main && ! jq -e --arg check "$check" 'any(.[]; .type == "required_status_checks"
    and any(.parameters.required_status_checks[]; .context == $check))' "$tmp/body" >/dev/null 2>&1; then
    gap "$repo" settings "missing required check $check"
  fi

  if ((gaps == before)); then
    printf '%s: ok\n' "$repo"
  fi
}

for repo in "${repos[@]}"; do
  check_repo "$repo"
done

if ((gaps)); then
  exit 1
fi
