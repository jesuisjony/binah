#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
checker=scripts/check-research-manifest.sh
good=tests/fixtures/research/good
manifest=$good/MANIFEST.json
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

reject() {
  if bash "$checker" "$@" 2>/dev/null; then
    echo "Unexpectedly accepted $*" >&2
    exit 1
  fi
}

bash "$checker" "$manifest"
bash "$checker" "$manifest" "$good"
cp "$good/report.txt" "$tmp/"
reject "$manifest" "$tmp"
printf 'Sample\n' > "$tmp/replay.txt"
reject "$manifest" "$tmp"

for change in 'del(.command)' 'del(.artifacts[1].sha256)' '.results = {}' \
  '.holdout_used = "false"' '.end_date = "2024-12-31"' '.commit = "abc"' \
  '.artifacts[0].size_bytes = true' '.artifacts[0].file = "../report.txt"' \
  '.artifacts[1].storage_ref = "id?token=x"' '.artifacts[0].storage_ref = "sig=x"'; do
  jq "$change" "$manifest" > "$tmp/invalid.json"
  echo "Checking rejection of $change"
  reject "$tmp/invalid.json"
done
