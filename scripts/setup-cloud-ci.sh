#!/usr/bin/env bash
set -euo pipefail
umask 077
root=/workspace/.cloud-dev
mkdir -p "$root"
cd "$root"
[[ $(dpkg --print-architecture) == amd64 && $(cut -d. -f1 /etc/debian_version) == 13 ]] || { echo "Requires Debian 13 amd64" >&2; exit 1; }
download() {
  local file=$1 digest=$2 url=$3
  if [[ ! -f $file ]] || ! echo "$digest  $file" | sha256sum -c --status; then
    curl --fail --silent --show-error --location --retry 3 "$url" -o "$file.part"
    echo "$digest  $file.part" | sha256sum -c -
    mv "$file.part" "$file"
  fi
}
npm install --prefix "$root/tools" --no-audit --no-fund --save-exact bun@1.3.14 pnpm@11.28.9
while read -r package digest; do
  file=${package}_17.12-0+deb13u1_amd64.deb
  download "$file" "$digest" "https://deb.debian.org/debian/pool/main/p/postgresql-17/$file"
  dpkg-deb -x "$file" "$root/postgres"
done <<'PACKAGES'
libpq5 b93ae6e06672919c28eb018e7e13af34f1a94fc357f21e28488d339faf53ec98
postgresql-client-17 53466b127f3f6e95c7a30352db7fcdd7b83d2143a03efbdcd005032b5047aa83
postgresql-17 72443dcedfa0bdfa79dafdf414c18498b89929eeee1555e987c87154f3082fea
PACKAGES
export PATH="${CARGO_HOME:-$HOME/.cargo}/bin:$PATH"
if ! command -v rustup >/dev/null; then
  download rustup-init b1c8cb14e30889e7e2999e6b69e62d9e9b9ffc0f4df8180564d306d9680e6c55 https://static.rust-lang.org/rustup/archive/1.29.3/x86_64-unknown-linux-gnu/rustup-init
  chmod 700 rustup-init
  ./rustup-init -y --no-modify-path --default-toolchain none
fi
rustup toolchain install 1.98.1 --profile minimal --component rustfmt,clippy --no-self-update
cat >activate-ci.sh.new <<'ACTIVATE'
export PATH="/workspace/.cloud-dev/tools/node_modules/.bin:/workspace/.cloud-dev/postgres/usr/lib/postgresql/17/bin:${CARGO_HOME:-$HOME/.cargo}/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/.cloud-dev/postgres/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export RUSTUP_TOOLCHAIN=1.98.1
ACTIVATE
source ./activate-ci.sh.new
[[ $(bun --version) == 1.3.14 && $(pnpm --version) == 11.28.9 ]]
for command in postgres initdb pg_ctl psql createdb cargo rustc rustfmt cargo-clippy; do
  "$command" --version
done
mv activate-ci.sh.new activate-ci.sh
