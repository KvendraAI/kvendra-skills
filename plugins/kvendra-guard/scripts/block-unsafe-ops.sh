#!/usr/bin/env bash
#
# block-unsafe-ops.sh — kvendra-skills PreToolUse hook, v2 (policy-driven)
#
# Reads the local broker-policy YAML materialised at the workspace root
# (`.kvendra-protected`, synced from STD-<PROJECT>-BROKER-POLICY by the
# /sync-claudemd --policy-only skill action) and enforces it on every Bash
# tool invocation.
#
# Wire contract: IF-KVD-SKILLS-HOOK-CONTRACT v1.0.
# Policy schema:  IF-KVD-SKILLS-BROKER-POLICY v1.1 (additive break_glass block).
# Source of truth: STD-KVD-BROKER-POLICY (and additive STD-KVD-<COMP>-BROKER-POLICY overrides).
#
# Modes:
#   strict     — any block_bash hit → exit 2.
#   permissive — block_bash hit → exit 2 ONLY if no allow_bash override.
#   hybrid     — block_bash hit; allow_bash overrides a block hit.
#
# Break-glass (IF-KVD-SKILLS-BROKER-POLICY 1.0 → 1.1, additive; schema_version
# NOT bumped — still `1`):
#   Optional top-level mapping `break_glass:` with keys:
#     enabled        (bool)   — master switch.
#     pubkey_ed25519 (string) — base64 ed25519 pubkey pinned by sync-claudemd.
#     grant_path     (string, optional) — informational; the CLI resolves the
#                                         grant from the active local session.
#   On a REAL block-hit, BEFORE emitting the block, if break_glass.enabled==true
#   and pubkey_ed25519 is present, the hook invokes `kvendra verify-grant`
#   (stdin JSON {workspace_root, op, pubkey}; exit 0 = grant applies → ALLOW,
#   exit !=0 = fail-closed → BLOCK with `Break-glass: <reason>` on line 1).
#   INVOCATION IS CONDITIONAL (NFR-PERF-1): the common read-only / no-break-glass
#   path NEVER spawns verify → 0ms overhead.
#   FAIL-CLOSED: if `kvendra` is not on PATH when verify is needed → BLOCK
#   (NOT fail-open, unlike jq/awk missing).
#
# Legacy marker:
#   If only the legacy `.kvendra-workspace` marker is present (no
#   `.kvendra-protected`), the hook exits 2 with a hard error pointing
#   to `/sync-claudemd --policy-only`. The hardcoded seed strict policy
#   that previously covered the transition window was removed in
#   v1.2.0-alpha.2.
#
# Built-in rule (REQ-KVD-11F906 RF-SK-4, before any policy/marker lookup):
#   a Bash command that mentions a `.kvendra` path component → exit 2, unless
#   every mention is a plain relative path outside the home's reach or an
#   absolute path outside the home (fail-closed, ISSUE-KVD-BECAD8). Textual
#   brake, not a control.
#
# Fail-safe:
#   - stdin malformed / `tool_name` != Bash / no marker found → exit 0.
#   - YAML malformed / schema_version unsupported → exit 2 (fail-closed).
#   - jq / awk missing → exit 0 (fail-open with stderr warning).

set -euo pipefail

# Directory of the hook's helper files (the YAML reader). Derived once from
# this script's own path, the same way communication-stop-check.sh finds its
# data file, so it does not depend on CLAUDE_PLUGIN_ROOT being exported.
case "${BASH_SOURCE[0]}" in
  */*) HOOK_LIB_DIR="${BASH_SOURCE[0]%/*}/lib" ;;
  *) HOOK_LIB_DIR="./lib" ;;
esac

INPUT="$(cat)"

if ! command -v jq >/dev/null 2>&1; then
  echo "[kvendra-skills hook] jq not available — hook disabled (fail-open)." >&2
  exit 0
fi
if ! command -v awk >/dev/null 2>&1; then
  echo "[kvendra-skills hook] awk not available — hook disabled (fail-open)." >&2
  exit 0
fi

TOOL_NAME="$(printf '%s' "$INPUT" | jq -r '.tool_name // empty')"
[[ "$TOOL_NAME" != "Bash" ]] && exit 0

COMMAND="$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')"
CWD="$(printf '%s' "$INPUT" | jq -r '.cwd // empty')"
[[ -z "$CWD" ]] && CWD="$PWD"

# Built-in rule (REQ-KVD-11F906 RF-SK-4): Bash never touches the local vault
# directory. Independent of the policy and of the marker, so it applies
# everywhere. Textual, so a brake and not a control (STD-KVD-D31D54): the
# vault's encryption and the broker protect the values.
#
# Fail-closed (ISSUE-KVD-BECAD8). A command that mentions a `.kvendra` path
# component (case-insensitive; `.kvendra-protected`, `.kvendra-workspace` and
# `aws.kvendra.x` are not mentions) is blocked UNLESS every mention is safe:
#   (a) a plain relative path (`.kvendra`, `./.kvendra/x`, `repo/.kvendra`):
#       segments of [A-Za-z0-9._-], no `.` or `..` segment after a leading
#       `./`, no quote; the cwd and the directory that holds the mention are
#       not the home, an ancestor of it, or a directory beside a home (its
#       parent is an ancestor of the home, or /Users or /home);
#   (b) an absolute path with no `.` or `..` segment and no `//`, not under
#       the home and not the home, an ancestor or a directory beside a home
#       (`/Users/x/.kvendra` stays blocked). Quotes around it are allowed.
# Whatever the mentions, the command is blocked when it has an expansion the
# hook cannot resolve (`$`, backtick, `~`, backslash), a directory change or
# a nested shell (`cd`, `pushd`, `popd`, `eval`, `exec`, `ln`, `chroot`,
# `sudo`, `su`, `sh -c`…, `-C<dir>`, `--chdir`, `--git-dir`, `--work-tree`…),
# or a word that is `/`, the home or an ancestor of it (`find / -name
# .kvendra`), a glob over an absolute path, or a `..` segment. Existing
# directories and symlinks are resolved with `cd -P`, and compared by identity
# (`-ef`) with the home and its ancestors, so aliases of the home
# (`/System/Volumes/Data/Users/x`, `/proc/self/root/home/x`) are caught; those
# alias prefixes, `/dev/fd` and a first segment that starts with `.` (`/.vol`,
# `/.nofollow`) are blocked outright. Constructs the hook cannot follow are
# blocked too: `xargs`, `find -exec`/`-execdir`/`-ok`/`-okdir`, `chdir`,
# `source` or `.`, heredocs and herestrings, and interpreters (perl, python,
# ruby, node, php, awk, tcsh, csh, busybox, osascript…). A non-ASCII
# character right before `vendra` (the Kelvin sign K, which APFS folds to k)
# is blocked. `$KVENDRA_HOME`, when set, is blocked by value and by name.
# Where the rule cannot tell, it blocks.
VAULT_HIT=0
VAULT_WHY=""
# The helpers return in VR_R, without command substitution (no fork per call).
vr_trim() { # an absolute path without trailing slashes; "" → "/"
  VR_R="$1"
  while [[ "$VR_R" == */ ]]; do VR_R="${VR_R%/}"; done
  [[ -z "$VR_R" ]] && VR_R="/"
  return 0
}
vr_parent() { VR_R="${1%/*}"; [[ -z "$VR_R" ]] && VR_R="/"; return 0; }
VR_OLDPWD="$PWD"
vr_phys() { # the physical path of an existing directory, else ""
  VR_R=""
  if [[ -d "$1" ]] && cd -P -- "$1" 2>/dev/null; then
    VR_R="$PWD"
    while [[ "$VR_R" == //* ]]; do VR_R="${VR_R#/}"; done
    cd -- "$VR_OLDPWD" 2>/dev/null || true
  fi
  return 0
}
vr_in() { # <needle> <items...>
  local n="$1" x; shift
  for x in "$@"; do [[ "$n" == "$x" ]] && return 0; done
  return 1
}
vr_under() { # <path> <bases...>: the path is a base or below one
  local p="$1" b; shift
  for b in "$@"; do
    [[ "$b" == "/" || "$p" == "$b" || "$p" == "$b/"* ]] && return 0
  done
  return 1
}
vr_same() { # <path> <items...>: the path exists and is the same file as one item
  local p="$1" x; shift
  [[ -e "$p" ]] || return 1
  for x in "$@"; do [[ -e "$x" && "$p" -ef "$x" ]] && return 0; done
  return 1
}
vr_prefix_is_home() { # <abs path>: the path or an existing prefix of it is the home
  local q="$1"
  while :; do
    vr_same "$q" "${VR_HOMES[@]}" && return 0
    [[ "$q" == "/" ]] && return 1
    vr_parent "$q"; q="$VR_R"
  done
}
VR_HOMES=(); VR_ANCS=(/Users /home); VR_VAULTS=()
vr_add_home() {
  local h a
  vr_trim "$1"; h="$VR_R"
  VR_HOMES+=("$h"); VR_VAULTS+=("${h%/}/.kvendra")
  a="$h"
  while [[ "$a" != "/" ]]; do
    vr_parent "$a"; a="$VR_R"
    VR_ANCS+=("$a")
  done
}
vr_homelike() { # <abs dir>: the home, an ancestor of it, or a directory beside a home
  vr_in "$1" "${VR_HOMES[@]}" && return 0
  vr_in "$1" "${VR_ANCS[@]}" && return 0
  vr_same "$1" "${VR_HOMES[@]}" "${VR_ANCS[@]}" && return 0
  vr_parent "$1"
  vr_in "$VR_R" "${VR_ANCS[@]}" && return 0
  vr_same "$VR_R" "${VR_ANCS[@]}" && return 0
  return 1
}
vr_unsafe_dir() { # <abs dir> <a|b>: also checks its physical path and its .kvendra
  local d="$1" ph
  vr_homelike "$d" && return 0
  [[ "$2" == b ]] && vr_under "$d" "${VR_HOMES[@]}" && return 0
  [[ "$2" == b ]] && vr_prefix_is_home "$d" && return 0
  vr_phys "$d"; ph="$VR_R"
  if [[ -n "$ph" ]]; then
    vr_homelike "$ph" && return 0
    [[ "$2" == b ]] && vr_under "$ph" "${VR_HOMES[@]}" && return 0
  fi
  vr_phys "${d%/}/.kvendra"; ph="$VR_R"
  [[ -n "$ph" ]] && vr_under "$ph" "${VR_VAULTS[@]}" && return 0
  vr_same "${d%/}/.kvendra" "${VR_VAULTS[@]}" && return 0
  return 1
}
vr_block() { VAULT_HIT=1; VAULT_WHY="$1"; }

shopt -s nocasematch
# $KVENDRA_HOME, by value (lexical and physical) and by name.
VR_KH=""
case "${KVENDRA_HOME:-}" in
  "~")   VR_KH="${HOME:-}" ;;
  "~/"*) VR_KH="${HOME:-}/${KVENDRA_HOME#\~/}" ;;
  /*)    VR_KH="$KVENDRA_HOME" ;;
esac
if [[ -n "$VR_KH" ]]; then
  vr_trim "$VR_KH"; VR_KH="$VR_R"
  vr_phys "$VR_KH"; VR_KHP="$VR_R"
  if [[ "$VR_KH" != "/" && "$COMMAND" == *"$VR_KH"* ]] || \
     [[ -n "$VR_KHP" && "$VR_KHP" != "/" && "$COMMAND" == *"$VR_KHP"* ]]; then
    vr_block "names KVENDRA_HOME"
  fi
  VR_VAULTS+=("$VR_KH")
  [[ -n "$VR_KHP" ]] && VR_VAULTS+=("$VR_KHP")
fi
[[ "$COMMAND" == *KVENDRA_HOME* ]] && vr_block "names KVENDRA_HOME"

# A non-ASCII character right before `vendra` (the Kelvin sign K folds to k
# on APFS). Checked byte-wise in the C locale, then the locale is restored.
VR_LC_SET="${LC_ALL+x}"; VR_LC="${LC_ALL-}"
LC_ALL=C
VR_NONASCII_RE=$'[\x80-\xff][vV][eE][nN][dD][rR][aA]'
[[ "$COMMAND" =~ $VR_NONASCII_RE ]] && vr_block "non-ASCII character before vendra"
if [[ -n "$VR_LC_SET" ]]; then LC_ALL="$VR_LC"; else unset LC_ALL; fi

# Every `.kvendra` path component: not preceded or followed by [A-Za-z0-9_.-].
VR_PAT='.[kK][vV][eE][nN][dD][rR][aA]'
VR_POS=()
vr_rest="$COMMAND"; vr_off=0
while [[ "$vr_rest" == *$VR_PAT* ]]; do
  vr_head="${vr_rest%%$VR_PAT*}"
  vr_p=$(( vr_off + ${#vr_head} ))
  vr_prev=""
  if (( vr_p > 0 )); then vr_prev="${COMMAND:$((vr_p - 1)):1}"; fi
  vr_next="${COMMAND:$((vr_p + 8)):1}"
  if [[ ! "$vr_prev" =~ [A-Za-z0-9_.-] && ! "$vr_next" =~ [A-Za-z0-9_.-] ]]; then
    VR_POS+=("$vr_p")
  fi
  vr_off=$(( vr_p + 8 )); vr_rest="${COMMAND:$vr_off}"
done

if [[ $VAULT_HIT -eq 0 && ${#VR_POS[@]} -gt 0 ]]; then
  if [[ -z "${HOME:-}" || "${HOME:0:1}" != "/" ]]; then vr_block "no absolute HOME"; fi
  if [[ $VAULT_HIT -eq 0 ]]; then
    vr_add_home "$HOME"
    vr_phys "$HOME"; VR_HP="$VR_R"
    vr_trim "$HOME"
    [[ -n "$VR_HP" && "$VR_HP" != "$VR_R" ]] && vr_add_home "$VR_HP"
    case "$COMMAND" in
      *'$'*|*'`'*|*'~'*|*'\'*) vr_block "expansion or escape" ;;
    esac
  fi
  VR_CHDIR_RE='(^|[^A-Za-z0-9_.-])(cd|pushd|popd|chdir|eval|exec|source|ln|chroot|sudo|su|doas|runuser|xargs|parallel|watch|sh|bash|zsh|dash|ksh|fish|tcsh|csh|busybox|perl|python[0-9.]*|ruby|node|nodejs|deno|bun|php|awk|gawk|mawk|nawk|osascript|lua|tclsh|expect)($|[^A-Za-z0-9_.-])'
  VR_FINDEXEC_RE='(^|[[:space:]])-(exec|execdir|ok|okdir)($|[[:space:]])'
  VR_DOTCMD_RE=$'(^|[;&|(\n])[[:space:]]*\\.[[:space:]]'
  VR_ALIAS_RE='/system/volumes/data|/proc/[^/[:space:]]*/(root|cwd|fd)|/dev/fd($|/)|(^|[^A-Za-z0-9_.-])/\.[^/[:space:]]'
  VR_LONGDIR_RE='(^|[[:space:]])--(chdir|directory|cwd|git-dir|work-tree|prefix)([=[:space:]]|$)'
  if [[ $VAULT_HIT -eq 0 ]]; then
    if [[ "$COMMAND" =~ $VR_CHDIR_RE || "$COMMAND" =~ $VR_LONGDIR_RE ]]; then
      vr_block "directory change, nested shell or interpreter"
    fi
    [[ "$COMMAND" =~ $VR_FINDEXEC_RE ]] && vr_block "find -exec or -execdir"
    [[ "$COMMAND" =~ $VR_DOTCMD_RE ]] && vr_block "source with ."
    [[ "$COMMAND" == *'<<'* ]] && vr_block "heredoc or herestring"
    [[ "$COMMAND" =~ $VR_ALIAS_RE ]] && vr_block "alias of the file system root"
    shopt -u nocasematch
    [[ "$COMMAND" =~ (^|[[:space:]])-[A-Za-z]*C ]] && vr_block "directory option -C"
    shopt -s nocasematch
  fi
  # Words that name /, the home or an ancestor of it, a glob over an absolute
  # path, or a `..` segment.
  if [[ $VAULT_HIT -eq 0 ]]; then
    vr_words="${COMMAND//[;|&<>()]/ }"
    set -f
    for vr_t in $vr_words; do
      vr_t="${vr_t//\"/}"; vr_t="${vr_t//\'/}"
      case "$vr_t" in -*) [[ "$vr_t" == *=* ]] || continue ;; esac
      [[ "$vr_t" == *=* ]] && vr_t="${vr_t#*=}"
      [[ -z "$vr_t" ]] && continue
      if [[ "$vr_t" == /* ]]; then
        case "$vr_t" in
          *//*|*/./*|*/../*|*/.|*/..) vr_block "dot segment or // in $vr_t"; break ;;
          *[\*\?\[\]\{\}]*) vr_block "glob over an absolute path"; break ;;
        esac
        vr_d="$vr_t"
      else
        case "/$vr_t/" in */../*) vr_block "parent segment in $vr_t"; break ;; esac
        vr_d="${CWD%/}/$vr_t"
      fi
      vr_trim "$vr_d"; vr_dt="$VR_R"
      if vr_in "$vr_dt" "${VR_HOMES[@]}" || vr_in "$vr_dt" "${VR_ANCS[@]}"; then
        vr_block "names the home or an ancestor"; break
      fi
      # Symlinks and aliases (`/System/Volumes/Data/Users/x`): by identity.
      if vr_same "$vr_d" "${VR_HOMES[@]}" "${VR_ANCS[@]}"; then
        vr_block "same file as the home or an ancestor"; break
      fi
    done
    set +f
  fi
  # Each mention must be form (a) or (b).
  if [[ $VAULT_HIT -eq 0 ]]; then
    for vr_p in "${VR_POS[@]}"; do
      vr_i=$(( vr_p - 1 ))
      while (( vr_i >= 0 )); do
        case "${COMMAND:$vr_i:1}" in [[:space:]]|';'|'|'|'&'|'<'|'>'|'('|')') break ;; esac
        vr_i=$(( vr_i - 1 ))
      done
      vr_s=$(( vr_i + 1 ))
      vr_x="${COMMAND:$vr_s:$((vr_p - vr_s))}"
      vr_xs="${vr_x//\"/}"; vr_xs="${vr_xs//\'/}"
      vr_b="${COMMAND:0:$vr_p}"; vr_dq="${vr_b//[^\"]/}"; vr_sq="${vr_b//[^\']/}"
      vr_b="${COMMAND:0:$vr_s}"; vr_dq0="${vr_b//[^\"]/}"; vr_sq0="${vr_b//[^\']/}"
      if [[ "$vr_x" != "$vr_xs" ]]; then
        # Quotes are allowed only around an absolute path whose word starts
        # with an opening quote.
        if [[ "$vr_xs" != /* || ( "${vr_x:0:1}" != '"' && "${vr_x:0:1}" != "'" ) ]] || \
           (( ${#vr_dq0} % 2 == 1 || ${#vr_sq0} % 2 == 1 )); then
          vr_block "quoted mention"; break
        fi
      elif (( ${#vr_dq} % 2 == 1 || ${#vr_sq} % 2 == 1 )); then
        vr_block "mention inside a quoted string"; break
      fi
      if [[ "$vr_xs" == /* ]]; then
        # (b) absolute; `.`, `..` and `//` were refused with the words above.
        if [[ ! "$vr_xs" =~ ^/([A-Za-z0-9._+@,=-]+/)*$ ]]; then vr_block "absolute path form"; break; fi
        vr_trim "$vr_xs"
        if vr_unsafe_dir "$VR_R" b; then vr_block "absolute path in or beside a home"; break; fi
      else
        # (a) plain relative.
        if [[ ! "$vr_xs" =~ ^([A-Za-z0-9._-]+/)*$ ]]; then vr_block "relative path form"; break; fi
        vr_x2="$vr_xs"
        while [[ "$vr_x2" == ./* ]]; do vr_x2="${vr_x2#./}"; done
        case "/$vr_x2" in */./*|*/../*) vr_block "dot segment"; break ;; esac
        if [[ "${CWD:0:1}" != "/" ]]; then vr_block "relative cwd"; break; fi
        vr_trim "$CWD"
        if vr_unsafe_dir "$VR_R" a; then vr_block "cwd in or beside a home"; break; fi
        vr_trim "${CWD%/}/$vr_x2"
        if vr_unsafe_dir "$VR_R" a; then vr_block "relative path in or beside a home"; break; fi
      fi
    done
  fi
fi
shopt -u nocasematch
if [[ $VAULT_HIT -eq 1 ]]; then
  printf '%s\n' \
    "[KVD-PROTECTED] Bash access to the Kvendra vault directory (~/.kvendra) is blocked by the kvendra-skills built-in rule (RF-SK-4). Local values and credentials live there: use \`kvendra vars status\` / \`kvendra vars list\` (value-free) or ask the owner to run the command in their own terminal." \
    "Para ver un allowlist usa \`kvendra secret show-allowlist <profile_id>\` (CLI ≥ 0.7.0)." \
    "" \
    "Command: ${COMMAND}" \
    "Rule: ${VAULT_WHY}" \
    "" \
    "This rule is a local brake, not a control: the protection of the values is" \
    "the vault's encryption and the broker." >&2
  exit 2
fi

# Walk up from $CWD looking first for .kvendra-protected, then legacy
# .kvendra-workspace. Resolution is session-cwd-scoped per PAT-KVD-C995E9 L2.
DIR="$CWD"
PROTECTED_PATH=""
LEGACY_PATH=""
MARKER_DIR=""
MARKER_KIND=""

while :; do
  if [[ -z "$PROTECTED_PATH" && -f "$DIR/.kvendra-protected" ]]; then
    PROTECTED_PATH="$DIR/.kvendra-protected"
    MARKER_DIR="$DIR"
    MARKER_KIND=".kvendra-protected"
    break
  fi
  if [[ -z "$LEGACY_PATH" && -f "$DIR/.kvendra-workspace" ]]; then
    LEGACY_PATH="$DIR/.kvendra-workspace"
    # Do not break yet — keep walking up in case a .kvendra-protected
    # exists higher in the tree. If we reach root without finding one,
    # we fall back to LEGACY_PATH below.
  fi
  PARENT="$(dirname "$DIR")"
  [[ "$PARENT" == "$DIR" ]] && break
  DIR="$PARENT"
done

# If we never found .kvendra-protected but did find a legacy marker,
# use the legacy marker (transition release).
if [[ -z "$PROTECTED_PATH" && -n "$LEGACY_PATH" ]]; then
  MARKER_DIR="$(dirname "$LEGACY_PATH")"
  MARKER_KIND=".kvendra-workspace"
fi

# No marker at all → not a Kvendra-protected workspace → allow.
[[ -z "$MARKER_DIR" ]] && exit 0

# ------------------------------------------------------------------
# Helper: emit canonical [KVD-PROTECTED] error to stderr + exit 2.
# Args: $1=matched_pattern, $2=std_id, $3=version, $4=mode, $5=primitive,
#       $6=install_hint, $7=break_glass_reason (optional)
#
# The first stderr line ALWAYS starts with `[KVD-PROTECTED]` (machine-parseable
# prefix per IF-KVD-SKILLS-HOOK-CONTRACT). When break-glass was evaluated and
# did not apply, the reason is appended to line 1 as `Break-glass: <reason>`.
# ------------------------------------------------------------------
emit_block() {
  local pattern="$1" std_id="$2" version="$3" mode="$4" primitive="$5" hint="$6" bg_reason="${7:-}"
  local bg_suffix=""
  [[ -n "$bg_reason" ]] && bg_suffix=" Break-glass: ${bg_reason}."
  printf '%s\n' \
    "[KVD-PROTECTED] Bash op '${pattern}' blocked by policy '${std_id}' v${version} (mode: ${mode}).${bg_suffix} Use broker primitive '${primitive}' instead. Install hint: ${hint}" \
    "" \
    "Workspace root: ${MARKER_DIR}" \
    "Marker:         ${MARKER_KIND}" \
    "Command:        ${COMMAND}" \
    "" \
    "Read-only Bash (git status/log/diff, gh issue view, aws sts" \
    "get-caller-identity, etc.) IS allowed. The hook only blocks writes /" \
    "deploys that need credentialed broker primitives." >&2
  exit 2
}

# Match a single regex against $COMMAND (extended regex). Returns 0 on hit.
match_re() {
  local re="$1"
  printf '%s' "$COMMAND" | grep -qE -e "$re"
}

# Extract first matching pattern from a list (one regex per line), echo it on hit.
first_match() {
  local list="$1"
  while IFS= read -r re; do
    [[ -z "$re" ]] && continue
    if match_re "$re"; then
      printf '%s' "$re"
      return 0
    fi
  done <<< "$list"
  return 1
}

# Find the broker primitive bound to a matched op_pattern. Reads pairs lines:
#   op_pattern<TAB>primitive
# Returns the primitive on first op_pattern that matches $COMMAND.
lookup_primitive() {
  local pairs="$1"
  while IFS=$'\t' read -r op prim; do
    [[ -z "$op" ]] && continue
    if match_re "$op"; then
      printf '%s' "$prim"
      return 0
    fi
  done <<< "$pairs"
  printf '%s' "kvendra.shell"  # default fallback
}

# ------------------------------------------------------------------
# Break-glass (IF-KVD-SKILLS-BROKER-POLICY 1.1)
# ------------------------------------------------------------------

# Derive a concrete `<primitive>.<op>` token for the verify-grant request,
# matching the `kvendra bypass --ops` vocabulary (e.g. `kvendra.git.push`,
# `kvendra.aws.s3_sync`, `kvendra.npm.publish`). The op suffix is sniffed from
# the actual $COMMAND. Unknown verbs fall back to the bare primitive — the CLI's
# op-in-scope check then fails closed, which is the safe default.
# Args: $1=primitive (e.g. kvendra.git). Echoes the op token.
derive_op() {
  local primitive="$1" suffix=""
  case "$primitive" in
    kvendra.git)
      if   match_re 'git[[:space:]]+push';        then suffix="push"
      elif match_re 'git[[:space:]]+commit';      then suffix="commit"
      elif match_re 'git[[:space:]]+tag';         then suffix="tag"
      elif match_re 'git[[:space:]]+merge';       then suffix="merge"
      elif match_re 'git[[:space:]]+rebase';      then suffix="rebase"
      fi
      ;;
    kvendra.aws)
      if   match_re 'aws[[:space:]]+s3[[:space:]]+sync'; then suffix="s3_sync"
      elif match_re 'aws[[:space:]]+s3[[:space:]]+cp';   then suffix="s3_cp"
      elif match_re 'aws[[:space:]]+s3[[:space:]]+rm';   then suffix="s3_rm"
      elif match_re 'aws[[:space:]]+cloudfront';         then suffix="cloudfront"
      elif match_re 'aws[[:space:]]+lambda';             then suffix="lambda"
      elif match_re 'aws[[:space:]]+cloudformation';     then suffix="cloudformation"
      fi
      ;;
    kvendra.github)
      if   match_re 'gh[[:space:]]+release'; then suffix="release"
      elif match_re 'gh[[:space:]]+pr';      then suffix="pr"
      elif match_re 'gh[[:space:]]+issue';   then suffix="issue"
      fi
      ;;
    kvendra.npm)   match_re 'npm[[:space:]]+publish'   && suffix="publish" ;;
    kvendra.pypi)  match_re '(pip|twine)[[:space:]]+(upload|publish)' && suffix="upload" ;;
  esac
  if [[ -n "$suffix" ]]; then
    printf '%s.%s' "$primitive" "$suffix"
  else
    printf '%s' "$primitive"
  fi
}

# Evaluate break-glass for a real block-hit.
# Sets global BG_VERDICT to one of: allow | none | <verify-reason> (e.g.
# expired, out-of-scope, invalid-signature, unavailable, malformed).
# Returns 0 (ALLOW) only when the grant applies; returns 1 otherwise.
# CONDITIONAL: only ever called on a confirmed block-hit, and only spawns the
# `kvendra verify-grant` subprocess when break-glass is enabled + a pubkey is
# pinned. FAIL-CLOSED: `kvendra` missing on PATH → reason `unavailable`, BLOCK.
# Args: $1=primitive (resolved via lookup_primitive).
maybe_break_glass() {
  local primitive="$1"
  BG_VERDICT="none"

  # Not opted in → no break-glass, no subprocess (0ms overhead even on block).
  [[ "$BG_ENABLED" != "true" ]] && return 1
  [[ -z "$BG_PUBKEY" ]] && return 1

  # Fail-closed: verify is needed but the CLI is absent.
  if ! command -v kvendra >/dev/null 2>&1; then
    BG_VERDICT="unavailable"
    return 1
  fi

  local op req verdict reason rc
  op="$(derive_op "$primitive")"
  req="$(jq -nc \
    --arg ws "$MARKER_DIR" \
    --arg op "$op" \
    --arg pk "$BG_PUBKEY" \
    '{workspace_root: $ws, op: $op, pubkey: $pk}')"

  set +e
  verdict="$(printf '%s' "$req" | kvendra verify-grant 2>/dev/null)"
  rc=$?
  set -e

  if [[ "$rc" -eq 0 ]]; then
    BG_VERDICT="allow"
    return 0
  fi

  # Map the CLI's machine reason to a stable hook reason, best-effort.
  reason="$(printf '%s' "$verdict" | jq -r '.reason // empty' 2>/dev/null)"
  case "$reason" in
    expired)             BG_VERDICT="expired" ;;
    out_of_scope|*scope*) BG_VERDICT="out-of-scope" ;;
    signature_invalid|*signature*) BG_VERDICT="invalid-signature" ;;
    no_session|*session*) BG_VERDICT="no-session" ;;
    key_mismatch|*key*)  BG_VERDICT="invalid-signature" ;;
    workspace*)          BG_VERDICT="workspace-mismatch" ;;
    "")                  BG_VERDICT="invalid-signature" ;;
    *)                   BG_VERDICT="$reason" ;;
  esac
  return 1
}

# ------------------------------------------------------------------
# Path A — legacy .kvendra-workspace only (hard error, no fallback)
# ------------------------------------------------------------------
if [[ "$MARKER_KIND" == ".kvendra-workspace" ]]; then
  printf '%s\n' \
    "[KVD-PROTECTED] legacy marker .kvendra-workspace at ${MARKER_DIR} is no longer supported. Run /sync-claudemd --policy-only to materialise .kvendra-protected from STD-KVD-BROKER-POLICY, then retry. The hardcoded seed strict policy that covered the v1.2.0-alpha.1 transition window was removed in v1.2.0-alpha.2." \
    "" \
    "Command: ${COMMAND}" >&2
  exit 2
fi

# ------------------------------------------------------------------
# Path B — .kvendra-protected (canonical policy-driven path)
# ------------------------------------------------------------------

# Minimal pure-awk YAML reader (the program lives in lib/yaml-reader.awk,
# run by path with `awk -f`). Supports:
#   - top-level scalar keys (mode, broker_install_hint, broker_min_version,
#     schema_version, std_id, synced_version)
#   - top-level list keys (block_bash, allow_bash) as sequences of `- '<re>'`
#     or `- "<re>"` lines
#   - top-level list of mappings (require_broker) where each item has
#     `op_pattern:` and `primitive:` keys
#
# Outputs key/value lines on stdout in the form:
#   SCALAR<TAB><key><TAB><value>
#   LIST<TAB><key><TAB><value>           (one line per array item)
#   PAIR<TAB><key><TAB><k1>=<v1>;<k2>=<v2>
#
# On parse error → prints `ERROR<TAB><line>:<col>:<reason>` on stderr and
# returns exit 1.

YAML_DUMP="$(awk -f "${HOOK_LIB_DIR}/yaml-reader.awk" "$PROTECTED_PATH" 2>&1)" || YAML_ERR=$?

if [[ "${YAML_ERR:-0}" -ne 0 ]]; then
  printf '%s\n' \
    "[KVD-PROTECTED] malformed .kvendra-protected at ${PROTECTED_PATH} — YAML parse error. Re-sync via /sync-claudemd --policy-only." >&2
  exit 2
fi

# Extract policy fields.
MODE=""
INSTALL_HINT=""
STD_ID="STD-KVD-BROKER-POLICY"
SYNCED_VERSION="0"
SCHEMA_VERSION="1"
BLOCK_RES=""
ALLOW_RES=""
REQ_BROKER_PAIRS=""
# break_glass sub-mapping (IF-KVD-SKILLS-BROKER-POLICY 1.1, additive).
BG_ENABLED=""
BG_PUBKEY=""
BG_GRANT_PATH=""

while IFS=$'\t' read -r kind key val; do
  [[ -z "$kind" ]] && continue
  case "$kind" in
    SCALAR)
      case "$key" in
        mode) MODE="$val" ;;
        broker_install_hint) INSTALL_HINT="$val" ;;
        std_id) STD_ID="$val" ;;
        synced_version) SYNCED_VERSION="$val" ;;
        schema_version) SCHEMA_VERSION="$val" ;;
      esac
      ;;
    LIST)
      case "$key" in
        block_bash) BLOCK_RES="${BLOCK_RES}${val}"$'\n' ;;
        allow_bash) ALLOW_RES="${ALLOW_RES}${val}"$'\n' ;;
      esac
      ;;
    PAIR)
      if [[ "$key" == "require_broker" ]]; then
        op="${val#op_pattern=}"; op="${op%%;primitive=*}"
        prim="${val#*;primitive=}"
        REQ_BROKER_PAIRS="${REQ_BROKER_PAIRS}${op}"$'\t'"${prim}"$'\n'
      fi
      ;;
    BG)
      case "$key" in
        enabled) BG_ENABLED="$val" ;;
        pubkey_ed25519) BG_PUBKEY="$val" ;;
        grant_path) BG_GRANT_PATH="$val" ;;
      esac
      ;;
  esac
done <<< "$YAML_DUMP"

# Validate schema_version.
if [[ "$SCHEMA_VERSION" != "1" ]]; then
  printf '%s\n' \
    "[KVD-PROTECTED] unsupported schema_version '${SCHEMA_VERSION}' in ${PROTECTED_PATH}. Hook v2 supports schema_version 1. Upgrade kvendra-skills or re-sync." >&2
  exit 2
fi

# Validate mode.
case "$MODE" in
  strict|permissive|hybrid) : ;;
  *)
    printf '%s\n' \
      "[KVD-PROTECTED] invalid mode '${MODE}' in ${PROTECTED_PATH}. Must be strict|permissive|hybrid. Re-sync via /sync-claudemd --policy-only." >&2
    exit 2
    ;;
esac

# ------------------------------------------------------------------
# Decide on a confirmed block-hit (after allow-override ruled out):
# try break-glass first, otherwise emit the block. Shared by all modes so
# the conditional-verify invariant lives in exactly one place.
#
# NFR-PERF-1: maybe_break_glass() only spawns `kvendra verify-grant` when
# break_glass.enabled==true AND a pubkey is pinned. The common path
# (read-only / no break-glass) never reaches here at all (no block-hit), and
# even a block-hit with break-glass disabled does NOT spawn verify.
# ------------------------------------------------------------------
decide_block() {
  local hit="$1"
  local prim
  prim="$(lookup_primitive "$REQ_BROKER_PAIRS")"
  if maybe_break_glass "$prim"; then
    # Grant applies → ALLOW, with an auditable visibility line.
    echo "[KVD-PROTECTED] break-glass ACTIVE: '${hit}' permitted under signed grant (op '$(derive_op "$prim")', workspace '${MARKER_DIR}'). Audited." >&2
    exit 0
  fi
  # No grant → block. Only annotate the block with a `Break-glass: <reason>`
  # when break-glass was actually opted into (enabled). When break-glass is
  # disabled/absent the output is byte-for-byte identical to today (NFR-COMPAT-1).
  local bg_reason=""
  [[ "$BG_ENABLED" == "true" ]] && bg_reason="$BG_VERDICT"
  emit_block "$hit" "$STD_ID" "$SYNCED_VERSION" "$MODE" "$prim" "$INSTALL_HINT" "$bg_reason"
}

# ------------------------------------------------------------------
# Mode dispatch
# ------------------------------------------------------------------
case "$MODE" in
  strict)
    if HIT="$(first_match "$BLOCK_RES")"; then
      decide_block "$HIT"
    fi
    exit 0
    ;;
  permissive)
    if HIT="$(first_match "$BLOCK_RES")"; then
      # Permissive: block only if NO allow_bash override matches.
      if first_match "$ALLOW_RES" >/dev/null; then
        exit 0
      fi
      decide_block "$HIT"
    fi
    exit 0
    ;;
  hybrid)
    if HIT="$(first_match "$BLOCK_RES")"; then
      # Hybrid: allow_bash can override a block hit.
      if first_match "$ALLOW_RES" >/dev/null; then
        exit 0
      fi
      decide_block "$HIT"
    fi
    exit 0
    ;;
esac
