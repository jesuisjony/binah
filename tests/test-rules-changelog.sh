#!/usr/bin/env bash
set -euo pipefail

version() {
  sed -nE '1s/^# .*\(v([0-9]+\.[0-9]+),.*/\1/p'
}

check_rules() {
  local base previous current untracked
  local paths=(rules.md fleet/CAT.md fleet/REPOS.md fleet/templates/)
  base=$(git merge-base HEAD origin/main) || return 1
  untracked=$(git ls-files --others --exclude-standard -- "${paths[@]}") || return 1
  if [[ -z $untracked ]] && git diff --quiet "$base" -- "${paths[@]}"; then
    return 0
  fi

  previous=$(git show "$base:rules.md" | version) || return 1
  current=$(version < rules.md) || return 1
  if [[ -z $current || $current == "$previous" ]]; then
    echo 'Bump the version in the rules.md header.' >&2
    return 1
  fi
  awk -v v="$current" '
    /^## / { log_section = ($0 == "## Changelog") }
    log_section && $1 == "-" && ("v" $2) == ("v" v) && NF > 2 { found = 1 }
    END { exit !found }
  ' rules.md || {
    echo "Add a rules.md changelog entry for $current." >&2
    return 1
  }
}

fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT
(
  cd "$fixture"
  git init -q -b main
  mkdir fleet
  printf '# Rules (v1.0, 2026-01-01)\n\n## Changelog\n- 1.0 Initial rules\n' > rules.md
  touch fleet/CAT.md
  git add .
  git -c user.name=Test -c user.email=test@example.org commit -qm baseline
  git update-ref refs/remotes/origin/main HEAD
  check_rules

  echo edit >> fleet/CAT.md
  if check_rules 2>/dev/null; then
    echo 'Accepted a fleet edit without a version bump.' >&2
    exit 1
  fi
  sed '1s/v1.0/v1.1/' rules.md > updated
  mv updated rules.md
  if check_rules 2>/dev/null; then
    echo 'Accepted a bump without a changelog entry.' >&2
    exit 1
  fi
  echo '- 1.1 Update Cat' >> rules.md
  check_rules
)

check_rules
