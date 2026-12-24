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
trap 'chmod -R u+rwx "$WORK" 2>/dev/null; rm -rf "$WORK"' EXIT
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
bash_case() { # <name> <command> <expected exit>; BC_CWD, BC_HOME, BC_KH override cwd, HOME, KVENDRA_HOME
  local in rc
  in="$(jq -nc --arg cmd "$2" --arg cwd "${BC_CWD:-$PROJ}" '{tool_name:"Bash", tool_input:{command:$cmd}, cwd:$cwd}')"
  printf '%s' "$in" | env -i PATH="/usr/bin:/bin:$JQ_DIR" HOME="${BC_HOME-$WORK/home}" ${BC_KH:+KVENDRA_HOME="$BC_KH"} \
    CLAUDE_PLUGIN_ROOT="$ROOT" bash "$ROOT/scripts/block-unsafe-ops.sh" >/dev/null 2>"$WORK/err"
  rc=$?
  if [[ "$rc" == "$3" ]] && ! grep -qE 'unrecognized option|invalid option' "$WORK/err"; then ok "$1 (exit $rc)"
  else bad "$1 (exit $rc, expected $3)"; sed 's/^/      err| /' "$WORK/err"; fi
}
bash_case "block-unsafe-ops blocks a commit with --no-verify" "git commit --no-verify -m x" 2
bash_case "block-unsafe-ops allows a plain commit" "git commit -m x" 0
# The vault rule (ISSUE-KVD-BECAD8, fail-closed). HOME is the copy's own "$WORK/home", so
# every path is built here, at run time. The project cwd sits two levels below $WORK,
# because a directory whose parent is an ancestor of the home could be another home.
VNAME=".kvendra"
VPROJ="$WORK/projects/p"; mkdir -p "$VPROJ" "$WORK/home"
VPHYS="$(cd -P "$WORK/home" && pwd -P)"
BC_CWD="$VPROJ"
bash_case "block-unsafe-ops blocks the vault under the absolute home" "ls $WORK/home/$VNAME" 2
bash_case "block-unsafe-ops blocks the vault under the physical home" "cat $VPHYS/$VNAME/x" 2
bash_case "block-unsafe-ops blocks // after the home" "cat $WORK/home//$VNAME/x" 2
bash_case "block-unsafe-ops blocks a home beside this one" "cat $WORK/someone/$VNAME/x" 2
bash_case "block-unsafe-ops lets a relative $VNAME pass" "ls $VNAME" 0
bash_case "block-unsafe-ops lets $VNAME in another directory pass" "ls $WORK/other/sub/$VNAME" 0
# A home with a space: blocked escaped or quoted.
mkdir -p "$WORK/my home"
BC_HOME="$WORK/my home"
bash_case "block-unsafe-ops blocks a home with an escaped space" "cat ${WORK}/my\\ home/$VNAME/x" 2
bash_case "block-unsafe-ops blocks a quoted home with a space" "cat \"$WORK/my home/$VNAME/x\"" 2
unset BC_HOME
# KVENDRA_HOME, by value and through a symlink, and nothing else.
KH="$WORK/kh-vault"; mkdir -p "$KH"; ln -s "$KH" "$VPROJ/$VNAME"
BC_KH="$KH"
bash_case "block-unsafe-ops blocks a path under KVENDRA_HOME" "cat $KH/vars.blob" 2
bash_case "block-unsafe-ops blocks KVENDRA_HOME by name" "ls \$KVENDRA_HOME" 2
bash_case "block-unsafe-ops blocks KVENDRA_HOME through a symlinked $VNAME" "cat $VNAME/vars.blob" 2
bash_case "block-unsafe-ops still lets a project file pass with KVENDRA_HOME set" "cat README.md" 0
unset BC_KH
bash_case "block-unsafe-ops lets a symlinked $VNAME pass without KVENDRA_HOME" "cat $VNAME/vars.blob" 0
# A symlink to the home, as a search root or as the directory of the mention.
ln -s "$WORK/home" "$WORK/homelink"; ln -s "$WORK/home" "$VPROJ/h"
bash_case "block-unsafe-ops blocks a symlink to the home as a root" "find $WORK/homelink -name $VNAME" 2
bash_case "block-unsafe-ops blocks $VNAME under a symlink to the home" "cat h/$VNAME/x" 2
# A home that does not exist on disk: only the lexical checks can see it.
BC_HOME="$WORK/ghost"
bash_case "block-unsafe-ops blocks a missing home as a root" "find $WORK/ghost -name $VNAME" 2
bash_case "block-unsafe-ops blocks a missing home written with //" "find /$WORK/ghost -name $VNAME" 2
bash_case "block-unsafe-ops blocks a missing home written with .." "find $WORK/ghost/x/.. -name $VNAME" 2
bash_case "block-unsafe-ops lets a relative $VNAME pass with a missing home" "ls $VNAME/notes" 0
# A missing home whose parent is missing too: no stat, no `cd -P`, only the strings.
BC_HOME="$WORK/nope/ghost"
bash_case "block-unsafe-ops blocks $VNAME beside a missing home" "cat $WORK/nope/other/$VNAME/x" 2
bash_case "block-unsafe-ops blocks $VNAME under a missing home" "cat $WORK/nope/ghost/sub/$VNAME/x" 2
# A $VNAME symlinked into a subdirectory of the vault, with HOME written through a
# symlink: only the physical vault path holds it. The same link written with a
# leading // (kept by `cd -P`) and a KVENDRA_HOME written through a symlink.
mkdir -p "$WORK/h2/home/$VNAME/sub" "$WORK/projects/q" "$WORK/projects/r" "$WORK/projects/s" "$KH/sub"
ln -s "$WORK/h2/home" "$WORK/h2link"
H2PHYS="$(cd -P "$WORK/h2/home" && pwd -P)"
ln -s "$H2PHYS/$VNAME/sub" "$WORK/projects/q/$VNAME"
ln -s "/$H2PHYS/$VNAME/sub" "$WORK/projects/r/$VNAME"
ln -s "$KH/sub" "$WORK/projects/s/$VNAME"; ln -s "$KH" "$WORK/khlink"
BC_HOME="$WORK/h2link"
BC_CWD="$WORK/projects/q"
bash_case "block-unsafe-ops blocks $VNAME linked into a subdirectory of the vault" "cat $VNAME/x" 2
BC_CWD="$WORK/projects/r"
bash_case "block-unsafe-ops blocks $VNAME linked into the vault through //" "cat $VNAME/x" 2
unset BC_HOME
BC_CWD="$WORK/projects/s"; BC_KH="$WORK/khlink"
bash_case "block-unsafe-ops blocks $VNAME linked under a symlinked KVENDRA_HOME" "cat $VNAME/x" 2
unset BC_KH; BC_CWD="$VPROJ"
# No HOME at all: the rule cannot tell where the vault is.
BC_HOME=""
bash_case "block-unsafe-ops blocks any $VNAME without a HOME" "ls $VNAME/notes" 2
# Identity (-ef), not only strings: aliases of the home or of an ancestor that `cd -P`
# cannot resolve. The ancestor "z" is not searchable (mode 000), so `cd -P` through a
# symlink to it fails while stat still sees the same file. As root the permissions do
# not apply and `cd -P` resolves the links instead; the cases are blocked either way.
mkdir -p "$WORK/z/home" "$WORK/links"
ln -s "$WORK/z" "$WORK/links/zlink"; ln -s "$WORK/z/home" "$WORK/links/homelink"
chmod 000 "$WORK/z/home"
BC_HOME="$WORK/z/home"
bash_case "block-unsafe-ops blocks an unsearchable alias of the home as a root" "find $WORK/links/homelink -name $VNAME" 2
bash_case "block-unsafe-ops blocks $VNAME under an unsearchable alias of the home" "cat $WORK/links/homelink/sub/$VNAME/x" 2
chmod 755 "$WORK/z/home"; chmod 000 "$WORK/z"
bash_case "block-unsafe-ops blocks $VNAME in an alias of an ancestor" "cat $WORK/links/zlink/$VNAME/x" 2
bash_case "block-unsafe-ops blocks $VNAME beside the home through an alias" "cat $WORK/links/zlink/someone/$VNAME/x" 2
chmod 755 "$WORK/z"
unset BC_HOME
# A symlinked $VNAME into an unsearchable KVENDRA_HOME: only stat can see it.
chmod 000 "$KH"; BC_KH="$KH"
bash_case "block-unsafe-ops blocks a symlinked $VNAME into an unsearchable KVENDRA_HOME" "cat $VNAME/vars.blob" 2
chmod 755 "$KH"; unset BC_KH BC_CWD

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
