#!/usr/bin/env bash
set -euo pipefail

run=$PWD/fleet/run.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME=$tmp PATH="$tmp/bin:$PATH" GIT_ALLOW_PROTOCOL=file
export GIT_CONFIG_GLOBAL=$tmp/.gitconfig
mkdir "$tmp/bin"
git config --global user.name Test
git config --global user.email test@example.org
git init -q -b main "$tmp/source"
git -C "$tmp/source" commit -qm baseline --allow-empty
git config --global url."$tmp/source".insteadOf https://github.com/jesuisjony/sample.git

cat > "$tmp/bin/codex" <<'STUB'
#!/usr/bin/env bash
pwd > "$HOME/cwd"
printf '%s\n' "${@: -1}" > "$HOME/prompt"
printf '%s\n' "$@" > "$HOME/args"
echo "blocked-by: none" >&2
echo "${REPORT:-Done}"
exit "${EXIT_CODE:-0}"
STUB
cat > "$tmp/bin/gh" <<'STUB'
#!/usr/bin/env bash
case "$1 $2" in
  'pr list')
    [[ " $* " == *" --head feat/issue-51 "* ]] || exit 2
    if [[ $STATE == NONE ]]; then
      echo '[]'
    else
      oid=$(git -C "$HOME/fleet/sample.git" rev-parse refs/heads/feat/issue-51)
      printf '[{"state":"%s","isDraft":%s,"headRefOid":"%s","isCrossRepository":false}]\n' "$STATE" "${IS_DRAFT:-false}" "${PR_HEAD:-$oid}"
    fi ;;
  'issue comment'|'issue edit') echo "$*" >> "$HOME/actions" ;;
  *) exit 2 ;;
esac
STUB
chmod +x "$tmp/bin/"*
export STATE=OPEN

expect_stuck() {
  : > "$tmp/actions"
  if "$run" "$@" sample 51; then exit 1; fi
  grep -q 'issue comment 51' "$tmp/actions"
  grep -q 'issue edit 51 .*--add-label stuck' "$tmp/actions"
}

skill=$HOME/.agents/skills/poteto-mode/SKILL.md
mkdir -p "${skill%/*}" "$tmp/no-codex"
touch "$skill"
ln -s "$(command -v bash)" "$(command -v grep)" "$tmp/bin/gh" "$tmp/no-codex/"
PATH="$tmp/no-codex" expect_stuck
grep -Fxq 'issue comment 51 -R jesuisjony/sample --body Preflight failed: codex is not installed or not on PATH.' "$tmp/actions"
rm "$skill"
expect_stuck
grep -Fxq 'issue comment 51 -R jesuisjony/sample --body Preflight failed: ~/.agents/skills/poteto-mode/SKILL.md is not readable.' "$tmp/actions"
[[ ! -e $tmp/cwd ]]
if compgen -G "$tmp/fleet/logs/*" >/dev/null; then exit 1; fi
rm "$tmp/actions"

touch "$skill"
wt=$tmp/fleet/wt/sample-51
"$run" sample 51
[[ $(cat "$tmp/cwd") == "$wt" ]]
[[ $(git -C "$tmp/fleet/sample.git" rev-parse --is-bare-repository) == true ]]
grep -Fxq gpt-6.3-astra "$tmp/args"
grep -Fxq model_reasoning_effort=low "$tmp/args"
grep -Fxq danger-full-access "$tmp/args"
grep -Fq 'issue comment that starts with Handoff:' "$tmp/prompt"
grep -Fq 'done, evidence, next, and blockers' "$tmp/prompt"
grep -Fq 'no amounts, wallets, or secrets' "$tmp/prompt"
grep -Fq 'Decisions not in the issue' "$tmp/prompt"
grep -Fq 'alternatives' "$tmp/prompt"
grep -Fq 'sample#51' "$tmp/prompt"
[[ $(cat "$tmp/prompt") != *"work in progress"* ]]

git -C "$tmp/source" commit -qm upstream --allow-empty
echo draft > "$wt/file"
"$run" sample 51
[[ $(git -C "$wt" rev-parse origin/main) == "$(git -C "$tmp/source" rev-parse HEAD)" ]]
grep -Fq '?? file' "$tmp/prompt"
grep -Fq "Continue it; don't start over." "$tmp/prompt"
git -C "$wt" add file
git -C "$wt" commit -qm 'partial work'
git -C "$tmp/fleet/sample.git" worktree remove "$wt"
"$run" sample 51
grep -Fq 'partial work' "$tmp/prompt"
grep -Fq "Continue it; don't start over." "$tmp/prompt"
[[ ! -e $tmp/actions ]]

expect_acceptance_prompt() {
  grep -Fq 'Use Refs #51 for partial, blocked, or unverified work' "$tmp/prompt"
  grep -Fq 'Use Closes #51 only after verifying every acceptance criterion' "$tmp/prompt"
  grep -Fq 'if the issue permits closure' "$tmp/prompt"
  grep -Fq 'List unmet criteria and remaining blockers in the handoff' "$tmp/prompt"
  [[ $(grep -Fo 'Closes #51' "$tmp/prompt" | wc -l) == 1 ]]
}

IS_DRAFT=true "$run" --draft sample 51
expect_acceptance_prompt
grep -Fq 'Open a draft PR' "$tmp/prompt"
grep -Fq 'auto-merge disabled' "$tmp/prompt"
[[ $(cat "$tmp/prompt") != *"enable squash auto-merge"* ]]
[[ ! -e $tmp/actions ]]
IS_DRAFT=true expect_stuck
expect_acceptance_prompt
grep -Fq 'Open a ready PR and enable squash auto-merge' "$tmp/prompt"
IS_DRAFT=true PR_HEAD=$(git -C "$wt" rev-parse HEAD^) expect_stuck --draft

EXIT_CODE=7 expect_stuck
REPORT='Blocked: cannot push' expect_stuck
REPORT=$'BLOCKED waiting for access\nPrivate details\nBLOCKED another reason' expect_stuck
grep -Fxq 'issue comment 51 -R jesuisjony/sample --body BLOCKED waiting for access' "$tmp/actions"
if grep -Eq 'Private details|another reason|blocked-by' "$tmp/actions"; then exit 1; fi
STATE=NONE expect_stuck

for STATE in NONE OPEN; do
  "$run" --prune
  [[ -d $wt ]]
done
for STATE in CLOSED MERGED; do
  echo edit >> "$wt/file"
  "$run" --prune
  grep -q edit "$wt/file"
  git -C "$wt" restore file
  touch "$wt/untracked"
  "$run" --prune
  [[ -f $wt/untracked ]]
  rm "$wt/untracked"
  PR_HEAD=$(git -C "$wt" rev-parse HEAD^) "$run" --prune
  [[ -d $wt ]]
  "$run" --prune
  [[ ! -e $wt ]]
  STATE=OPEN "$run" sample 51
done
echo 'fleet launcher ok'
