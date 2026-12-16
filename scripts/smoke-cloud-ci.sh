#!/usr/bin/env bash
set -euo pipefail
source /workspace/.cloud-dev/activate-ci.sh
[[ $(bun --version) == 1.3.14 && $(pnpm --version) == 11.28.9 ]]
[[ $(rustc --version) == "rustc 1.98.1 "* ]]
cargo clippy --version
cargo fmt --version
umask 077
sandbox=$(mktemp -d /var/tmp/binah-ci.XXXXXXXX)
cleanup() {
  if [[ -f $sandbox/data/postmaster.pid ]]; then
    pg_ctl -D "$sandbox/data" -m fast -w stop
  fi
  rm -rf -- "$sandbox"
}
trap cleanup EXIT
initdb -D "$sandbox/data" -U postgres -A trust >/dev/null
pg_ctl -D "$sandbox/data" -l "$sandbox/log" -o "-k $sandbox -h ''" -w start
[[ $(psql -X -h "$sandbox" -U postgres -Atc 'show server_version_num') == 17???? ]]
