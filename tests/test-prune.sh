#!/usr/bin/env bash
set -euo pipefail

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME=$tmp PATH="$tmp/bin:$PATH"
mkdir -p "$tmp/bin" "$tmp/fleet/wt"
bare=$tmp/fleet/my-repo.git
tree=$tmp/fleet/wt/my-repo-51
git init -q "$tmp/source"
git -C "$tmp/source" -c user.name=Test -c user.email=test@example.org commit -qm baseline --allow-empty
git clone -q --bare "$tmp/source" "$bare"

cat > "$tmp/bin/gh" <<'STUB'
#!/usr/bin/env bash
case "$1 $2" in
  'issue view')
    [[ $3 == 51 && " $* " == *" -R jesuisjony/my-repo "* ]] || exit 2
    printf '{"state":"%s"}\n' "$ISSUE" ;;
  api\ *)
    [[ $* == *'repos/jesuisjony/my-repo/pulls?'* ]] || exit 2
    cat "$HOME/pulls"
    exit "${API_EXIT:-0}" ;;
  *) exit 2 ;;
esac
STUB
chmod +x "$tmp/bin/gh"

prune() {
  fleet/run.sh --prune > "$tmp/out" 2> "$tmp/err"
  if grep 'fatal:' "$tmp/err"; then exit 1; fi
}

kept() {
  prune
  [[ -d $tree && $(wc -l < "$tmp/out") == 1 ]]
  grep -Fiq "my-repo-51: $1" "$tmp/out"
}

git -C "$bare" worktree add -q --detach "$tree"
export ISSUE=CLOSED
echo '[{"state":"closed","merged_at":"2026-12-28T00:00:00Z","body":"Closes #51","head":{"ref":"fix/sample"}}]' > "$tmp/pulls"
prune
[[ ! -e $tree ]]
git -C "$bare" worktree add -q --detach "$tree"
touch "$tree/untracked"
kept dirty
[[ -f $tree/untracked ]]
rm "$tree/untracked"
API_EXIT=1 kept 'lookup failed'
echo '[{"state":"open","body":"Refs #51","head":{"ref":"follow-up"}}]' >> "$tmp/pulls"
kept 'open PR'
sed -i 's/Refs #51/Refs #510/' "$tmp/pulls"
prune
[[ ! -e $tree ]]

export ISSUE=OPEN
git -C "$bare" worktree add -q --detach "$tree"
echo '[]' > "$tmp/pulls"
kept 'no linked PR'
echo '[{"state":"closed","body":"Refs #51","head":{"ref":"fix/sample"}}]' > "$tmp/pulls"
prune
[[ ! -e $tree ]]

git -C "$bare" worktree add -q --detach "$tree"
echo '[]' > "$tmp/pulls"
ISSUE=CLOSED prune
[[ ! -e $tree ]]
echo 'detached prune ok'
