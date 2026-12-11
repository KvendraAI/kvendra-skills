#!/bin/sh
#
# client-header.sh — the headersHelper of the kvendra-cloud MCP server.
#
# Claude Code runs this command when it connects the plugin's MCP server
# (.mcp.json: "headersHelper": "sh scripts/client-header.sh", working
# directory = the plugin's root) and merges the JSON object it prints into the
# request headers. It prints exactly one header:
#
#   {"X-Kvendra-Client":"kvendra-skills/<version>"}
#
# where <version> is the top-level "version" of .claude-plugin/plugin.json, so
# the engine sees the plugin's real version on every request while the command
# string in .mcp.json stays the same across releases (Claude Code asked for a
# new sign-in when 2.0.0 added its static header, so the version is computed
# at connection time instead).
#
# On any failure it prints {} (no header) and still exits 0: the engine never
# blocks a call for a missing header.
#
# Rules this script keeps (checked by tests/client-header/run.sh and the CI
# step "client header matches the plugin version"):
#   - POSIX sh (also runs under bash 3.2 and dash); no jq, no network, no writes.
#   - Reads one file, plugin.json, and at most its first 64 KiB.
#   - stdout carries only the JSON object; stderr stays empty.
#   - It never prints Authorization or any header other than X-Kvendra-Client
#     (an Authorization header would make Claude Code stop using OAuth).
#   - The version must be x.y.z (digits only, no leading zeros), at most 49
#     characters, so the header value stays within the engine's 64 characters.
#     Anything else -> {}.
#   - Only the top-level "version" counts. The key must occur exactly once in
#     the file and sit at depth 1 (inside the outer object, outside any nested
#     object or array; braces inside strings are ignored). A "version" key in a
#     nested object, before or after the top-level one, makes the script print
#     {} instead of guessing.

exec 2>/dev/null
LC_ALL=C
export LC_ALL

empty() {
  printf '%s\n' '{}'
  exit 0
}

pj="${CLAUDE_PLUGIN_ROOT:-.}/.claude-plugin/plugin.json"
[ -f "$pj" ] && [ -r "$pj" ] || empty

# The whole file on one line (plugin.json is small; read at most 64 KiB).
content=$(dd if="$pj" bs=65536 count=1 2>/dev/null | tr -d '\r\n') || empty
[ -n "$content" ] || empty

# The same text with every JSON escape (backslash + one character) removed: what
# is left of each string has no quote inside, so quotes delimit strings exactly.
plain=$(printf '%s' "$content" | sed 's/\\.//g')

# How many times the key "version" appears: one newline per occurrence. It must
# be exactly once, both in the raw text and in the text without escapes.
count_key() {
  printf '%s' "$1" | sed 's/"version"[[:space:]]*:/\
/g' | wc -l | tr -d ' '
}
[ "$(count_key "$content")" = "1" ] || empty
[ "$(count_key "$plain")" = "1" ] || empty

# Depth of the key: the text before it, strings removed, must open exactly one
# more { than it closes, and close every [ it opens.
prefix=$(printf '%s' "$plain" | sed -e 's/"version"[[:space:]]*:.*//' -e 's/"[^"]*"//g')
nchars() { printf '%s' "$prefix" | tr -cd "$1" | wc -c | tr -d ' '; }
ob=$(nchars '{'); cb=$(nchars '}'); os=$(nchars '['); cs=$(nchars ']')
[ $((ob - cb)) -eq 1 ] && [ "$os" -eq "$cs" ] || empty

# The value, from the raw text: only digits and dots between the quotes.
version=$(printf '%s' "$content" |
  sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([0-9.]*\)"[[:space:]]*[,}].*/\1/p')

[ -n "$version" ] || empty
[ "${#version}" -le 49 ] || empty
printf '%s\n' "$version" |
  grep -Eq '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$' || empty

printf '{"X-Kvendra-Client":"kvendra-skills/%s"}\n' "$version"
exit 0
