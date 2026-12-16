#!/usr/bin/env bash
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
for file in bots/routines/*.md; do
  if [[ $(grep -c '^Status:' "$file") != 1 ]] || ! grep -Eq '^Status: (running|manual|parked|historical)([ .]|$)' "$file"; then
    printf '%s needs exactly one valid Status: line\n' "$file" >&2
    exit 1
  fi
done
