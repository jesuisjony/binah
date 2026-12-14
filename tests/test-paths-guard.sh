#!/usr/bin/env bash
set -euo pipefail

guard="$(git rev-parse --show-toplevel)/scripts/check-paths-guard.sh"
fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT
cd "$fixture"
unset PR_LABELS BASE_REF
git init -q -b main
git config user.name Test
git config user.email test@example.org
echo old > config.json
git add .
git commit -qm baseline
git branch feature
touch upstream
git add .
git commit -qm upstream
git update-ref refs/remotes/origin/main HEAD

git switch -q feature
git mv config.json moved.json
mkdir -p native/app
touch native/app/config.json 'native/build file' README.md
git add .
git commit -qm changes

expect() {
  local expected=$1 status=0
  shift
  output=$("$guard" "$@" 2>&1) || status=$?
  if [[ $status != "$expected" ]]; then
    printf 'Expected exit %s, got %s for %s\n%s\n' "$expected" "$status" "$*" "$output" >&2
    exit 1
  fi
}

expect 1 'store build' config.json 'native/**'
[[ $output == *'store build'* ]]
for path in config.json native/app/config.json 'native/build file'; do
  grep -Fxq "$path" <<< "$output"
done
[[ $output != *README.md* && $output != *moved.json* ]]
expect 1 'store build' config.json
[[ $output != *native/app/config.json* ]]
expect 0 'store build' native upstream 'native/*.json' 'app/config.json' 'build file'
expect 1 'store build' '**/app/*.json'
PR_LABELS='other,store build,ready' expect 0 'store build' config.json
PR_LABELS=$'ready\nstore build' expect 0 'store build' config.json
PR_LABELS='store build later' expect 1 'store build' config.json
BASE_REF=HEAD expect 0 'store build' config.json
expect 2
expect 2 label
expect 2 '' config.json
expect 2 label ''
