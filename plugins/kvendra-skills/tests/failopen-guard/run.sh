#!/usr/bin/env bash
#
# run.sh — guard test for the match_re fail-open of block-unsafe-ops.sh
# (ISSUE-KVD-9984DD, guards the fix of ISSUE-KVD-BB785A).
#
# Up to 3.0.0, match_re ran `grep -qE "$re"`. A policy pattern that starts with
# '-' (e.g. '--no-verify([[:space:]]|$)') was read by grep as an option: grep
# exited 2, the hook took it as no-match and the command ran (fail-open). 3.0.1
# passes the pattern with `grep -e`. The fix shipped with its own fixture
# (tests/hook/fixtures/dash-leading-pattern) in the same commit, so reverting
# that commit removed the fixture too and CI stayed green with the fail-open
# back (local rehearsal RUN-KVD-0F769F). This test lives in its own directory
# and its own commit, so it survives that revert and fails it.
#
# It is parametrised over every known copy of the hook, relative to the repo
# root:
#   plugins/kvendra-skills/scripts/block-unsafe-ops.sh   (3.x)
#   plugins/kvendra-guard/scripts/block-unsafe-ops.sh    (kvendra-guard, 4.x)
# A copy that is absent from this tree is reported and skipped; at least one
# copy must be present, otherwise the test fails (green by absence is not a
# pass). KVD_FAILOPEN_HOOKS (space-separated paths) replaces the list.
#
# Cases, per hook, in a temp workspace with a strict policy whose block_bash
# and require_broker patterns start with '-':
#   1. a command with --no-verify is blocked: exit 2, [KVD-PROTECTED], and the
#      primitive is kvendra.git (the dash-leading op_pattern matched too);
#   2. git commit -n (short form) is blocked by the '-n' pattern;
#   3. a plain commit without either flag is allowed (exit 0);
#   and in every case grep never complains about an unknown option on stderr.
# The command strings are input data for the hook; nothing here runs git.
#
# Usage: bash plugins/kvendra-skills/tests/failopen-guard/run.sh   Exit 0 = all pass.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"

if ! command -v jq >/dev/null 2>&1; then
  echo "FAIL  jq is required (the hook fails open without it, so this test cannot run)"
  exit 1
fi

if [[ -n "${KVD_FAILOPEN_HOOKS:-}" ]]; then
  read -r -a CANDIDATES <<< "$KVD_FAILOPEN_HOOKS"
else
  CANDIDATES=(
    "plugins/kvendra-skills/scripts/block-unsafe-ops.sh"
    "plugins/kvendra-guard/scripts/block-unsafe-ops.sh"
  )
fi

WORK="$(mktemp -d -t kvendra_failopen_guard.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

cat > "$WORK/.kvendra-protected" <<'YAML'
# ISSUE-KVD-9984DD guard test policy (ISSUE-KVD-BB785A): patterns starting with '-'.
schema_version: 1
std_id: STD-KVD-BROKER-POLICY
synced_version: 1
synced_at: 2026-12-18T00:00:00Z
synced_by: skill:test-fixture
checksum: deadbeef
cmp_overrides_applied: []

mode: strict
broker_install_hint: "Install kvendra-cli: cargo install kvendra"
broker_min_version: "0.4.0"

block_bash:
  - '--no-verify([[:space:]]|$)'
  - '-n([[:space:]]|$)'

allow_bash: []

require_broker:
  - op_pattern: '--no-verify'
    primitive: kvendra.git
  - op_pattern: '-n([[:space:]]|$)'
    primitive: kvendra.git
YAML

GREP_OPTION_ERROR='unrecognized option|invalid option|unknown option'

PASS=0
FAIL=0
TESTED=0

# $1=hook $2=label $3=command $4=expected_exit $5=expected stderr ERE ('' = none)
run_case() {
  local hook="$1" label="$2" cmd="$3" want_exit="$4" want_re="$5"
  local err="$WORK/stderr" got_exit ok=1
  jq -nc --arg cmd "$cmd" --arg cwd "$WORK" \
    '{tool_name: "Bash", tool_input: {command: $cmd}, cwd: $cwd}' \
    | bash "$hook" > /dev/null 2> "$err"
  got_exit=$?
  [[ "$got_exit" == "$want_exit" ]] || ok=0
  if [[ $ok -eq 1 && -n "$want_re" ]]; then
    grep -qE -e "$want_re" "$err" || ok=0
  fi
  if grep -qiE -e "$GREP_OPTION_ERROR" "$err"; then
    ok=0
  fi
  if [[ $ok -eq 1 ]]; then
    echo "PASS  $label (exit=$got_exit)"
    PASS=$((PASS+1))
  else
    echo "FAIL  $label (exit=$got_exit, expected=$want_exit)"
    [[ -n "$want_re" ]] && echo "       expected stderr ~ /$want_re/"
    echo "       forbidden stderr ~ /$GREP_OPTION_ERROR/"
    echo "       --- actual stderr ---"
    sed 's/^/       | /' "$err"
    echo "       --- end ---"
    FAIL=$((FAIL+1))
  fi
}

for rel in "${CANDIDATES[@]}"; do
  case "$rel" in
    /*) hook="$rel" ;;
    *) hook="$REPO_ROOT/$rel" ;;
  esac
  if [[ ! -f "$hook" ]]; then
    echo "SKIP  $rel (not in this tree)"
    continue
  fi
  TESTED=$((TESTED+1))
  echo "hook: $rel"
  run_case "$hook" "$rel: --no-verify is blocked" \
    "git commit --no-verify -m x" 2 \
    "^\[KVD-PROTECTED\] Bash op '--no-verify.*mode: strict.*kvendra\.git"
  run_case "$hook" "$rel: --no-verify at the end is blocked" \
    "git push origin main --no-verify" 2 \
    "^\[KVD-PROTECTED\] Bash op '--no-verify.*kvendra\.git"
  run_case "$hook" "$rel: commit -n is blocked" \
    "git commit -n -m x" 2 \
    "^\[KVD-PROTECTED\] Bash op '-n.*kvendra\.git"
  run_case "$hook" "$rel: a plain commit is allowed" \
    "git commit -m x" 0 ""
done

echo ""
echo "==== summary ===="
echo "hooks tested: $TESTED"
echo "passed: $PASS"
echo "failed: $FAIL"
if [[ $TESTED -eq 0 ]]; then
  echo "FAIL  no copy of block-unsafe-ops.sh found: the guard would be green by absence"
  exit 1
fi
[[ $FAIL -eq 0 ]] || exit 1
exit 0
