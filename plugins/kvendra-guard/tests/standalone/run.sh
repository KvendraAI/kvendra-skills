#!/usr/bin/env bash
# run.sh — kvendra-guard installs and works on its own (kvendra-skills 4.0.0, ISSUE-KVD-0DE183, check V4).
#
# Copies ONLY plugins/kvendra-guard to a fresh temporary directory, with no kvendra-skills
# beside it, and checks from that copy:
#   1. every hook `command` in hooks/hooks.json names a script that exists under
#      CLAUDE_PLUGIN_ROOT and is executable;
#   2. no hook or script of the plugin reaches into a sibling kvendra-skills directory;
#   3. block-unsafe-ops.sh, under a strict policy whose pattern starts with '-'
#      (ISSUE-KVD-BB785A), blocks `git commit --no-verify` with exit 2 and allows a plain commit;
#   4. deny-vault-paths.sh denies a Read under a decoy KVENDRA_HOME and stays silent elsewhere;
#   5. `claude plugin validate` accepts the copy, when the claude CLI is on PATH (skipped otherwise).
#
# Usage: bash plugins/kvendra-guard/tests/standalone/run.sh     Exit 0 = all pass. Needs jq.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$(cd "$HERE/../.." && pwd)"
command -v jq >/dev/null 2>&1 || { echo "ERROR: jq is required" >&2; exit 1; }
JQ_DIR="$(dirname "$(command -v jq)")"

WORK="$(mktemp -d -t kvendra_guard_standalone.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT
ROOT="$WORK/plugins/kvendra-guard"
mkdir -p "$WORK/plugins" "$WORK/home"
cp -R "$SRC" "$ROOT"
if [[ -e "$WORK/plugins/kvendra-skills" ]]; then echo "ERROR: kvendra-skills beside the copy" >&2; exit 1; fi

PASS=0; FAIL=0
ok()  { echo "PASS  $1"; PASS=$((PASS+1)); }
bad() { echo "FAIL  $1"; FAIL=$((FAIL+1)); }

# 1. Every hook command resolves inside the copy.
n=0
while IFS= read -r c; do
  [[ -z "$c" ]] && continue
  n=$((n+1))
  rel="$(printf '%s' "$c" | sed -n 's/.*"\${CLAUDE_PLUGIN_ROOT}\/\([^"]*\)".*/\1/p')"
  if [[ -z "$rel" ]]; then bad "hook command shape: $c"; continue; fi
  if [[ -f "$ROOT/$rel" && -x "$ROOT/$rel" ]]; then ok "hook command resolves: $rel"
  else bad "hook command resolves: $rel (missing or not executable)"; fi
done <<< "$(jq -r '.hooks[][] | .hooks[] | .command' "$ROOT/hooks/hooks.json")"
if [[ $n -gt 0 ]]; then ok "hooks.json lists $n commands"; else bad "hooks.json lists no command"; fi

# 2. Nothing reaches into kvendra-skills.
hits="$(grep -rnE '\.\./kvendra-skills|plugins/kvendra-skills' "$ROOT/hooks" "$ROOT/scripts" 2>/dev/null)"
if [[ -z "$hits" ]]; then ok "no reference to a sibling kvendra-skills"
else bad "no reference to a sibling kvendra-skills"; printf '%s\n' "$hits" | sed 's/^/      | /'; fi

# 3. block-unsafe-ops.sh: strict policy, patterns that start with '-'.
PROJ="$WORK/project"; mkdir -p "$PROJ"
cat > "$PROJ/.kvendra-protected" <<'POLICY'
schema_version: 1
std_id: STD-TEST-BROKER-POLICY
synced_version: 1
synced_at: 2026-12-17T00:00:00Z
synced_by: skill:test-fixture
checksum: deadbeef
cmp_overrides_applied: []

mode: strict
broker_install_hint: "Install kvendra-cli"
broker_min_version: "0.4.0"

block_bash:
  - '--no-verify([[:space:]]|$)'

allow_bash: []

require_broker:
  - op_pattern: '--no-verify'
    primitive: kvendra.git
POLICY
bash_case() { # <name> <command> <expected exit>
  local in rc
  in="$(jq -nc --arg cmd "$2" --arg cwd "$PROJ" '{tool_name:"Bash", tool_input:{command:$cmd}, cwd:$cwd}')"
  printf '%s' "$in" | env -i PATH="/usr/bin:/bin:$JQ_DIR" HOME="$WORK/home" CLAUDE_PLUGIN_ROOT="$ROOT" \
    bash "$ROOT/scripts/block-unsafe-ops.sh" >/dev/null 2>"$WORK/err"
  rc=$?
  if [[ "$rc" == "$3" ]] && ! grep -qE 'unrecognized option|invalid option' "$WORK/err"; then ok "$1 (exit $rc)"
  else bad "$1 (exit $rc, expected $3)"; sed 's/^/      err| /' "$WORK/err"; fi
}
bash_case "block-unsafe-ops blocks a commit with --no-verify" "git commit --no-verify -m x" 2
bash_case "block-unsafe-ops allows a plain commit" "git commit -m x" 0
# The vault rule is anchored to the home (ISSUE-KVD-BECAD8). HOME is the copy's own
# "$WORK/home", so the paths are built here, at run time.
VNAME=".kvendra"
bash_case "block-unsafe-ops blocks the vault under the absolute home" "ls $WORK/home/$VNAME" 2
bash_case "block-unsafe-ops blocks the vault under the physical home" "cat $(cd -P "$WORK/home" && pwd -P)/$VNAME/x" 2
bash_case "block-unsafe-ops lets a relative $VNAME pass" "ls $VNAME" 0
bash_case "block-unsafe-ops lets $VNAME in another directory pass" "ls $WORK/other/$VNAME" 0

# 4. deny-vault-paths.sh with a decoy KVENDRA_HOME.
DECOY="$WORK/decoy-vault"; mkdir -p "$DECOY"
file_case() { # <name> <path> <deny|silent>
  local in out rc got=silent
  in="$(jq -nc --arg p "$2" --arg cwd "$PROJ" '{hook_event_name:"PreToolUse", tool_name:"Read", tool_input:{file_path:$p}, cwd:$cwd}')"
  out="$(printf '%s' "$in" | env -i PATH="/usr/bin:/bin:$JQ_DIR" HOME="$WORK/home" KVENDRA_HOME="$DECOY" \
    CLAUDE_PLUGIN_ROOT="$ROOT" bash "$ROOT/scripts/deny-vault-paths.sh" 2>/dev/null)"
  rc=$?
  [[ "$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecision // empty' 2>/dev/null)" == "deny" ]] && got=deny
  if [[ $rc -eq 0 && "$got" == "$3" ]]; then ok "$1 ($got)"; else bad "$1 (rc=$rc, got $got, expected $3)"; fi
}
file_case "deny-vault-paths denies a read under the decoy KVENDRA_HOME" "$DECOY/vars.blob" deny
file_case "deny-vault-paths allows a read of a project file" "$PROJ/README.md" silent
file_case "deny-vault-paths denies a read under the home vault" "$WORK/home/$VNAME/x" deny
file_case "deny-vault-paths allows a relative $VNAME in the project" "$VNAME/notes" silent
file_case "deny-vault-paths allows $VNAME in another directory" "$WORK/other/$VNAME/notes" silent

# 5. claude plugin validate, when the CLI is available.
if command -v claude >/dev/null 2>&1; then
  if out="$(claude plugin validate "$ROOT" 2>&1)"; then ok "claude plugin validate (copy)"
  else bad "claude plugin validate (copy)"; printf '%s\n' "$out" | sed 's/^/      | /'; fi
else
  echo "SKIP  claude plugin validate (no claude CLI on PATH)"
fi

echo "----"
echo "standalone: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
