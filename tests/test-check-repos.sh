#!/usr/bin/env bash
set -euo pipefail

root=$(git rev-parse --show-toplevel)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export PATH=$tmp:$PATH GH_LOG=$tmp/log FLEET=$root/fleet

cat >"$tmp/gh" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$GH_LOG"
path='' expr=''
while (($#)); do
  case $1 in
    --jq) expr=$2; shift ;;
    repos/*) path=$1 ;;
  esac
  shift
done
repo=${path#repos/jesuisjony/}
repo=${repo%%/*}
broken=''
[[ ${BROKEN:-} == "$repo "* ]] && broken=${BROKEN#* }
notfound() {
  printf '{"message":"Not Found","status":"404"}\n'
  printf 'gh: Not Found (HTTP 404)\n' >&2
  return 1
}
content() { printf '{"content":%s}\n' "$(base64 | jq -Rs .)"; }
respond() {
  case $path in
    "repos/jesuisjony/$repo")
      printf '{"name":"%s","allow_auto_merge":true,"allow_squash_merge":true}\n' "$repo" ;;
    */labels)
      jq -c --arg drop "$broken" '[.[] | {name}] + [{name: "bug"}] | map(select(.name != $drop))' "$FLEET/labels.json" ;;
    */contents/.github/ISSUE_TEMPLATE/work.md)
      [[ $broken == work ]] && { notfound; return; }
      printf '## Why\n' | content ;;
    */contents/scripts/verify.sh)
      if [[ $broken == flaky ]]; then
        printf 'Get "https://api.github.com/%s": unexpected EOF\n' "$path" >&2
        return 1
      fi
      printf '#!/usr/bin/env bash\n' | content ;;
    */contents/.github/workflows/ci.yml)
      if [[ $broken == pinned ]]; then
        sed 's/gate.yml@main/gate.yml@6125eb4fc65f76e71529f1640f378f93988e689d # v1/' "$FLEET/templates/ci.yml" | content
      elif [[ $broken == ci ]]; then
        printf 'jobs:\n  verify:\n    runs-on: ubuntu-latest\n' | content
      elif [[ $repo == binah ]]; then
        content <"$FLEET/../.github/workflows/ci.yml"
      else
        content <"$FLEET/templates/ci.yml"
      fi ;;
    */contents/.github/workflows/scan-public-text.yml)
      [[ $broken == public-text ]] && { notfound; return; }
      if [[ $repo == binah ]]; then
        content <"$FLEET/../.github/workflows/scan-public-text.yml"
      else
        content <"$FLEET/templates/scan-public-text.yml"
      fi ;;
    */rules/branches/main)
      printf '%s\n' '[{"type":"deletion","parameters":{}},{"type":"required_status_checks","parameters":{"strict_required_status_checks_policy":false,"required_status_checks":[{"context":"verify / verify"}]}}]' ;;
    *)
      notfound ;;
  esac
}
body=$(respond) || { printf '%s\n' "$body"; exit 1; }
if [[ -n $expr ]]; then jq -r "$expr" <<<"$body"; else printf '%s\n' "$body"; fi
EOF
chmod +x "$tmp/gh"

run() {
  set +e
  out=$(bash "$root/fleet/check-repos.sh" "$@" 2>"$tmp/err")
  code=$?
  set -e
}

fail() {
  printf '%s\nexit %s\n%s\n' "$1" "$code" "$out" >&2
  exit 1
}

for label in p2 waiting-external needs-jhonny needs-expert paused; do
  BROKEN="whale $label" run whale
  [[ $code -eq 1 ]] || fail 'a repo missing a label must exit 1'
  [[ $out == "whale: missing label $label; fix: fleet/dispatch/sync-labels --apply" ]] || fail "a repo missing $label must report exactly that label"
done

run davar
[[ $code -eq 0 && $out == 'davar: ok' ]] || fail 'a conformant repo must print ok and exit 0'

BROKEN='davar ci' run davar
[[ $code -eq 1 && $out == 'davar: missing ci.yml calling gate.yml; fix: copy fleet/templates/ci.yml to .github/workflows/ci.yml' ]] ||
  fail 'a ci.yml without gate.yml must be the only gap'

BROKEN='lee public-text' run lee
[[ $code -eq 1 && $out == 'lee: missing scan-public-text.yml calling public-text.yml; fix: copy fleet/templates/scan-public-text.yml to .github/workflows/scan-public-text.yml' ]] ||
  fail 'a missing public-text caller must be the only gap'

BROKEN='whale pinned' run whale
[[ $code -eq 0 && $out == 'whale: ok' ]] || fail 'a ci.yml that pins gate.yml to a commit still calls the gate'

BROKEN='lee work' run lee
[[ $code -eq 1 && $out == 'lee: missing .github/ISSUE_TEMPLATE/work.md; fix: copy .github/ISSUE_TEMPLATE/work.md from binah' ]] ||
  fail 'a repo without the work template must report only that'

BROKEN='pana flaky' run pana
[[ $code -eq 1 && $out == 'pana: cannot read contents/scripts/verify.sh; fix: check gh auth and the repo name' ]] ||
  fail 'a read error must be reported as unreadable, not as a missing file'

run
[[ $code -eq 0 ]] || fail 'every conformant repo must exit 0'
grep -qx 'davar: ok' <<<"$out" && grep -qx 'whale: ok' <<<"$out" || fail 'no args must check the repos in fleet/REPOS.md'

run --apply
[[ $code -eq 2 ]] && grep -q usage "$tmp/err" || fail 'an unknown flag must print usage and exit 2'

[[ -s $GH_LOG ]] || fail 'gh was never called'
if grep -v '^api ' "$GH_LOG" || grep -E '(^| )(-X|--method|--input|-f|-F|--field|--raw-field)( |=|$)' "$GH_LOG"; then
  fail 'check-repos.sh made a gh call that is not a read'
fi

printf 'check repos ok\n'
