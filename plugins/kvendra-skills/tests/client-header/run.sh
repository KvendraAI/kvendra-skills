#!/usr/bin/env bash
#
# run.sh — the headersHelper scripts/client-header.sh (ISSUE-KVD-15F315, G7).
#
# The helper prints {"X-Kvendra-Client":"kvendra-skills/<version>"} from the
# top-level "version" of .claude-plugin/plugin.json, or {} on any failure, and
# always exits 0 with an empty stderr. Each case runs the helper under every
# shell available among /bin/sh, /bin/bash and dash, with a clean environment.
#
# Checks: the real plugin.json; CLAUDE_PLUGIN_ROOT on a temp copy (9.8.7); the
# cwd fallback when CLAUDE_PLUGIN_ROOT is unset or empty; missing or unreadable
# plugin.json -> {}; bad versions ("3.0", "3.0.0-rc1", "x", a number, too long,
# leading zeros such as "03.0.0") -> {}, while "0.0.0" and "10.20.30" are valid;
# a "version" key inside a nested object, before or after the top-level one, or
# only nested -> {} (documented choice: only a single depth-1 key counts, the
# helper never guesses); braces inside strings do not confuse the depth; a
# hostile version string never yields broken JSON or a second header; stdout
# never carries Authorization; the output is valid JSON (python3 json.loads when
# present, else a strict regex).
#
# Usage: bash tests/client-header/run.sh       Exit 0 = all pass.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HELPER="$PLUGIN_ROOT/scripts/client-header.sh"

WORK="$(mktemp -d -t kvendra_client_header.XXXXXX)"
trap 'chmod -R u+rwx "$WORK" 2>/dev/null; rm -rf "$WORK"' EXIT

SHELLS=""
for s in /bin/sh /bin/bash; do [ -x "$s" ] && SHELLS="$SHELLS $s"; done
if command -v dash >/dev/null 2>&1; then SHELLS="$SHELLS $(command -v dash)"; fi
echo "shells:$SHELLS"

HAVE_PY=0
command -v python3 >/dev/null 2>&1 && HAVE_PY=1

REAL_VERSION="$(sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$PLUGIN_ROOT/.claude-plugin/plugin.json" | head -1)"
if [[ ! "$REAL_VERSION" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
  echo "FAIL  cannot read the real plugin.json version ('$REAL_VERSION')"; exit 1
fi

# A plugin root with the given plugin.json body ('-' = no plugin.json at all).
mkroot() { # $1=name $2=body
  local d="$WORK/$1"
  mkdir -p "$d/.claude-plugin"
  [ "$2" = "-" ] || printf '%s\n' "$2" > "$d/.claude-plugin/plugin.json"
  printf '%s' "$d"
}

valid_json() { # $1=text
  if [ $HAVE_PY -eq 1 ]; then
    python3 -I -c 'import json,sys
d=json.loads(sys.argv[1])
assert isinstance(d,dict)
assert all(isinstance(k,str) and isinstance(v,str) for k,v in d.items())
assert set(d) <= {"X-Kvendra-Client"}' "$1" >/dev/null 2>&1
  else
    [[ "$1" == "{}" || "$1" =~ ^\{\"X-Kvendra-Client\":\"kvendra-skills/[0-9]+\.[0-9]+\.[0-9]+\"\}$ ]]
  fi
}

pass=0; fail=0
# $1=name $2=expected version ("" = expect {}) $3=cwd $4=CLAUDE_PLUGIN_ROOT mode:
#   set:<dir> | unset | empty
check() {
  local name="$1" want="$2" cwd="$3" mode="$4" sh out rc ok expected
  if [ -n "$want" ]; then
    expected="{\"X-Kvendra-Client\":\"kvendra-skills/$want\"}"
  else
    expected="{}"
  fi
  for sh in $SHELLS; do
    ok=1
    case "$mode" in
      set:*) out="$(cd "$cwd" && env -i PATH=/usr/bin:/bin CLAUDE_PLUGIN_ROOT="${mode#set:}" "$sh" "$HELPER" 2>"$WORK/stderr")"; rc=$? ;;
      empty) out="$(cd "$cwd" && env -i PATH=/usr/bin:/bin CLAUDE_PLUGIN_ROOT= "$sh" "$HELPER" 2>"$WORK/stderr")"; rc=$? ;;
      *)     out="$(cd "$cwd" && env -i PATH=/usr/bin:/bin "$sh" "$HELPER" 2>"$WORK/stderr")"; rc=$? ;;
    esac
    [ "$rc" -eq 0 ] || ok=0
    [ -s "$WORK/stderr" ] && ok=0
    [ "$out" = "$expected" ] || ok=0
    valid_json "$out" || ok=0
    case "$out" in *[Aa]uthorization*) ok=0 ;; esac
    # Exactly one line of output.
    [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = "1" ] || ok=0
    if [ $ok -eq 1 ]; then
      echo "PASS  $name [$sh]"; pass=$((pass+1))
    else
      echo "FAIL  $name [$sh] rc=$rc out=[$out] want=[$expected] stderr=[$(cat "$WORK/stderr")]"; fail=$((fail+1))
    fi
  done
}

# 1. The real plugin.json, the way Claude Code runs it (cwd = plugin root,
#    CLAUDE_PLUGIN_ROOT set), and with the cwd fallback alone.
check "real plugin.json (CLAUDE_PLUGIN_ROOT set)" "$REAL_VERSION" "$WORK" "set:$PLUGIN_ROOT"
check "real plugin.json (cwd fallback, unset)"    "$REAL_VERSION" "$PLUGIN_ROOT" unset
check "real plugin.json (cwd fallback, empty)"    "$REAL_VERSION" "$PLUGIN_ROOT" empty

# 2. CLAUDE_PLUGIN_ROOT wins over the cwd.
R=$(mkroot copy987 '{
  "name": "kvendra-skills",
  "description": "temp copy",
  "version": "9.8.7",
  "author": { "name": "Kvendra", "url": "https://kvendra.com" }
}')
check "temp copy 9.8.7 via CLAUDE_PLUGIN_ROOT"    "9.8.7" "$PLUGIN_ROOT" "set:$R"
check "temp copy 9.8.7 via cwd"                   "9.8.7" "$R" unset
R=$(mkroot oneline '{"name":"kvendra-skills","version":"10.20.30"}')
check "one-line plugin.json, version last"        "10.20.30" "$WORK" "set:$R"
R=$(mkroot crlf "$(printf '{\r\n  "name": "kvendra-skills",\r\n  "version": "1.2.3"\r\n}\r')")
check "CRLF plugin.json"                          "1.2.3" "$WORK" "set:$R"

# 3. Missing or unreadable plugin.json -> {}.
R=$(mkroot missing -)
check "missing plugin.json"                       "" "$WORK" "set:$R"
check "CLAUDE_PLUGIN_ROOT does not exist"         "" "$WORK" "set:$WORK/nowhere"
check "cwd fallback without plugin.json"          "" "$WORK" unset
R=$(mkroot isdir -); mkdir -p "$R/.claude-plugin/plugin.json"
check "plugin.json is a directory"                "" "$WORK" "set:$R"
R=$(mkroot emptyfile -); : > "$R/.claude-plugin/plugin.json"
check "empty plugin.json"                         "" "$WORK" "set:$R"
if [ "$(id -u)" != "0" ]; then
  R=$(mkroot unreadable '{"version":"1.2.3"}'); chmod 000 "$R/.claude-plugin/plugin.json"
  check "unreadable plugin.json"                  "" "$WORK" "set:$R"
fi

# 4. Bad versions -> {}.
n=0
for v in '3.0' '3.0.0-rc1' 'x' '' '3.0.0.1' 'v3.0.0' ' 3.0.0' '3..0' \
         '123456789012345678901234567890.12345678901234567.1'; do
  n=$((n+1))
  R=$(mkroot "bad$n" "{
  \"name\": \"kvendra-skills\",
  \"version\": \"$v\"
}")
  check "bad version '$v'"                        "" "$WORK" "set:$R"
done
# Leading zeros are not x.y.z -> {}; a plain 0 and multi-digit parts are fine.
n=0
for v in '03.0.0' '3.00.0' '3.0.00'; do
  n=$((n+1))
  R=$(mkroot "lead$n" "{ \"name\": \"kvendra-skills\", \"version\": \"$v\" }")
  check "leading zero '$v' -> {}"                 "" "$WORK" "set:$R"
done
for v in '0.0.0' '10.20.30'; do
  R=$(mkroot "ok$v" "{ \"name\": \"kvendra-skills\", \"version\": \"$v\" }")
  check "version '$v' -> header"                  "$v" "$WORK" "set:$R"
done
R=$(mkroot number '{ "name": "kvendra-skills", "version": 3 }')
check "version is a number"                       "" "$WORK" "set:$R"
R=$(mkroot noversion '{ "name": "kvendra-skills" }')
check "no version key"                            "" "$WORK" "set:$R"
R=$(mkroot notjson 'version 3.0.0')
check "not JSON"                                  "" "$WORK" "set:$R"

# 5. Only a single depth-1 "version" counts (documented): a nested one, before or
#    after the top-level one, or alone, gives {}; the helper never guesses.
R=$(mkroot nested '{
  "name": "kvendra-skills",
  "engine": { "version": "1.1.1" },
  "version": "3.0.0"
}')
check "nested version before top-level -> {}"     "" "$WORK" "set:$R"
R=$(mkroot nestedafter '{
  "name": "kvendra-skills",
  "version": "3.0.0",
  "engine": { "version": "1.1.1" }
}')
check "nested version after top-level -> {}"      "" "$WORK" "set:$R"
R=$(mkroot nestedonly '{ "name": "kvendra-skills", "engine": { "version": "1.1.1" } }')
check "only a nested version -> {}"               "" "$WORK" "set:$R"
R=$(mkroot inarray '{ "name": "kvendra-skills", "deps": [ { "version": "1.1.1" } ] }')
check "only a version inside an array -> {}"      "" "$WORK" "set:$R"
R=$(mkroot bracesinstrings '{ "description": "a } and a ] and { [ in text", "version": "2.3.4" }')
check "braces inside strings are ignored"         "2.3.4" "$WORK" "set:$R"
R=$(mkroot afterclosed '{ "a": { "b": [1, 2] }, "c": [ {"d": 1} ], "version": "5.6.7" }')
check "top-level after closed nested objects"     "5.6.7" "$WORK" "set:$R"
R=$(mkroot versionvalue '{ "kind": "version", "version": "7.7.7" }')
check "\"version\" also used as a string value"   "7.7.7" "$WORK" "set:$R"

# 6. Hostile version strings: never broken JSON, never a second header.
n=0
for v in '3.0.0\",\"Authorization\":\"Bearer x' '3.0.0"' \
         '3.0.0}' '3.0.0\n' '$(id)' '3.0.0;rm -rf /' "3.0.0'" '3.0.0\\'; do
  n=$((n+1))
  R=$(mkroot "hostile$n" "{ \"name\": \"kvendra-skills\", \"version\": \"$v\" }")
  check "hostile version #$n"                     "" "$WORK" "set:$R"
done
# A plugin.json that adds an Authorization key next to a clean version: only the
# version is read; the output still carries X-Kvendra-Client alone.
R=$(mkroot extrakey '{ "name": "kvendra-skills", "version": "3.0.0","Authorization":"Bearer x" }')
check "Authorization key in plugin.json is not echoed" "3.0.0" "$WORK" "set:$R"
R=$(mkroot hostilekey '{ "name": "kvendra-skills", "version": "3.0.0", "x": "\"version\": \"6.6.6\"" }')
check "escaped \"version\" inside a string"     "3.0.0" "$WORK" "set:$R"
R=$(mkroot hostileroot '{"version":"4.5.6"}')
mkdir -p "$WORK/we ird \$(id) ;dir/.claude-plugin"
cp "$R/.claude-plugin/plugin.json" "$WORK/we ird \$(id) ;dir/.claude-plugin/plugin.json"
check "CLAUDE_PLUGIN_ROOT with spaces and \$()"   "4.5.6" "$WORK" "set:$WORK/we ird \$(id) ;dir"

# 7. The helper itself writes nothing: the plugin root is unchanged.
before="$(cd "$PLUGIN_ROOT" && find . -newer "$HELPER" -print 2>/dev/null | sort)"
(cd "$PLUGIN_ROOT" && sh "$HELPER" >/dev/null 2>&1)
after="$(cd "$PLUGIN_ROOT" && find . -newer "$HELPER" -print 2>/dev/null | sort)"
if [ "$before" = "$after" ]; then echo "PASS  no writes in the plugin root"; pass=$((pass+1))
else echo "FAIL  the helper wrote into the plugin root"; fail=$((fail+1)); fi

echo ""
echo "client-header: $pass passed, $fail failed (json check: $([ $HAVE_PY -eq 1 ] && echo python3 || echo regex))"
[ "$fail" -eq 0 ]
