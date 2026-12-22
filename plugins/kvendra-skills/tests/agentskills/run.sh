#!/usr/bin/env bash
# Agent Skills conformance of the kvendra-skills package (kvendra-skills 4.0.0, ISSUE-KVD-0DE183, check V3).
#
# The SKILL.md files are the single source for Claude Code, Codex and Antigravity, so they must
# follow the agentskills.io format and name no client-specific tool prefix. Rules (one code each):
#   prefix_bound          a SKILL.md contains `mcp__` (the Kvendra server block included)
#   plugin_root_var       a SKILL.md contains CLAUDE_PLUGIN_ROOT
#   client_call           a SKILL.md writes a Claude Code call (`Skill(skill=`, `subagent_type=`, `Agent call`) outside a
#                         canonical `<!-- kvendra:... -->` block that names Claude Code as one option
#   slash_hint            a SKILL.md writes `/<skill-name>` or `/kvendra-skills:<skill-name>` (a Claude Code slash
#                         command for one of the package's skills) outside a canonical block; write "run the skill `<name>`". Skills listed in
#                         client-specific.tsv (next to tiers.tsv: Claude Code-only or documented known limits) are exempt
#   delegation_unnamed    a sentence outside canonical blocks launches, starts or runs a subagent, or launches a
#                         skill by name ("Launch `planner` with ..."), without "Run the skill `<name>`" (a role
#                         prompt, or the 3.0 phrasing Haiku took as optional: F4 blocks E and E2)
#   no_front_matter       no front-matter between two `---` lines at the top
#   key_not_allowed       a top-level key outside name, description, license, compatibility, metadata, allowed-tools
#   name_shape            name is not ^[a-z0-9]+(-[a-z0-9]+)*$ or is longer than 64 characters
#   name_dir_mismatch     name differs from the skill's directory
#   description_length    description is empty or longer than 1024 characters
#   compatibility_length  compatibility is longer than 500 characters
#   front_matter_tag      a front-matter value holds something shaped like <...>
#   metadata_not_string   a metadata entry is not `  key: "string"` (or single-quoted)
#   tier_mismatch         metadata.kvendra-tier or kvendra-review differs from tiers.tsv
#   tier_missing          tiers.tsv lists a skill that does not exist
#   tier_unlisted         a skill is not in tiers.tsv
#   hooks_present         the package has a hooks/ directory (hooks live in kvendra-guard)
#   scripts_present       the package has a script other than scripts/client-header.sh
#   hook_tests_present    the package has tests/hook/ (the hook suites and fixtures live in kvendra-guard;
#                         a merge from a 3.x branch can bring a fixture back there)
#
# Usage: bash run.sh               the fixtures, then the real package
#        bash run.sh --fixtures    the fixtures only
# Each fixture is fixtures/<case>/plugin (a package root) + fixtures/<case>/tiers.tsv, and
# fixtures/<case>/expect lists the codes it must produce, one per line (empty = none).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Lines with a Claude Code call shape, unless inside a canonical block that names Claude Code.
CALL_AWK='
FNR == NR {
  if ($0 ~ /^<!-- kvendra:[a-z0-9-]+ v[0-9]+ -->$/) { b++; inb = 1; next }
  if ($0 ~ /^<!-- \/kvendra:[a-z0-9-]+ -->$/) { inb = 0; next }
  if (inb && index($0, "Claude Code")) cc[b] = 1
  next
}
FNR == 1 { b = 0; inb = 0 }
$0 ~ /^<!-- kvendra:[a-z0-9-]+ v[0-9]+ -->$/ { b++; inb = 1; next }
$0 ~ /^<!-- \/kvendra:[a-z0-9-]+ -->$/ { inb = 0; next }
(index($0, "Skill(skill=") || index($0, "subagent_type=") || index($0, "Agent call")) && !(inb && cc[b]) { print FNR }'

FM_AWK='
NR == 1 { if ($0 != "---") { print "no_front_matter"; exit } fm = 1; next }
fm && $0 == "---" { closed = 1; exit }
fm {
  if ($0 ~ /^[^[:space:]]/) {
    key = $0; sub(/:.*/, "", key)
    val = $0; sub(/^[^:]*:[[:space:]]*/, "", val); sub(/[[:space:]]+$/, "", val)
    if (val ~ /^".*"$/ || val ~ /^\047.*\047$/) val = substr(val, 2, length(val) - 2)
    if (key !~ /^(name|description|license|compatibility|metadata|allowed-tools)$/) print "key_not_allowed"
    if (val ~ /<[^>]+>/) print "front_matter_tag"
    if (key == "name") {
      name = val
      if (val !~ /^[a-z0-9]+(-[a-z0-9]+)*$/ || length(val) > 64) print "name_shape"
      if (val != dir) print "name_dir_mismatch"
    }
    if (key == "description" && (length(val) < 1 || length(val) > 1024)) print "description_length"
    if (key == "compatibility" && length(val) > 500) print "compatibility_length"
    inmeta = (key == "metadata")
    next
  }
  if (inmeta) {
    if ($0 !~ /^  [a-z0-9][a-z0-9-]*: ("[^"]*"|\047[^\047]*\047)[[:space:]]*$/) { print "metadata_not_string"; next }
    k = $0; sub(/^  /, "", k); sub(/:.*/, "", k)
    v = $0; sub(/^[^:]*:[[:space:]]*/, "", v); sub(/[[:space:]]+$/, "", v); v = substr(v, 2, length(v) - 2)
    if (v ~ /<[^>]+>/) print "front_matter_tag"
    if (k == "kvendra-tier") tier = v
    if (k == "kvendra-review") review = v
  }
}
END {
  if (NR > 0 && fm && !closed) print "no_front_matter"
  if (fm && name == "") print "name_shape"
  printf "TIER\t%s\t%s\n", (tier == "" ? "-" : tier), (review == "" ? "-" : review)
}'

# Lines with `/<skill-name>` or `/kvendra-skills:<skill-name>` outside canonical blocks (-v names="a|b|c").
SLASH_AWK='
BEGIN {
  re = "(^|[^A-Za-z0-9_.:/~<-])/(" names ")([^A-Za-z0-9_:-]|$)"
  ns = "/kvendra-skills:(" names ")([^A-Za-z0-9_:-]|$)"
}
$0 ~ /^<!-- kvendra:[a-z0-9-]+ v[0-9]+ -->$/ { inb = 1; next }
$0 ~ /^<!-- \/kvendra:[a-z0-9-]+ -->$/ { inb = 0; next }
!inb && ($0 ~ re || $0 ~ ns) { print FNR }'

# Sentences that delegate to a subagent without "Run the skill `<name>`" (ISSUE-KVD-FEE133).
DELEG_AWK='
function flush(   n, i, s, parts) {
  if (p != "") {
    n = split(p, parts, /[.;:] /)
    for (i = 1; i <= n; i++) {
      s = tolower(parts[i])
      if ((s ~ /(^|[^a-z_])(launch|start|run)s? [^.]*subagents?([^a-z_]|$)/ || s ~ /(^|[^a-z_])(re-?)?launch(es|ed|ing)?[ \t]+`[a-z][a-z0-9:-]*`/) && index(parts[i], "Run the skill `") == 0) { print start ": " substr(parts[i], 1, 80) }
    }
  }
  p = ""
}
/^<!-- kvendra:[a-z0-9-]+ v[0-9]+ -->$/ { flush(); inb = 1; next }
/^<!-- \/kvendra:[a-z0-9-]+ -->$/ { inb = 0; next }
inb { next }
/^[ \t]*$/ || /^#/ || /^[ \t]*[-*|] / || /^[ \t]*[0-9]+\. / { flush() }
/^[ \t]*$/ { next }
{ if (p == "") start = FNR; p = p " " $0 }
END { flush() }
'

# check_tree <package root> <tiers.tsv>: prints one code per violation (with the file) on stdout.
check_tree() {
  local root="$1" tiers="$2" f dir out got want names exempt
  names="$(ls "$root/skills" | sed 's/[.]/[.]/g' | paste -sd '|' -)"
  exempt="$(dirname "$tiers")/client-specific.tsv"
  for f in "$root"/skills/*/SKILL.md; do
    [ -f "$f" ] || continue
    dir="$(basename "$(dirname "$f")")"
    grep -q 'mcp__' "$f" && echo "prefix_bound $dir"
    grep -q 'CLAUDE_PLUGIN_ROOT' "$f" && echo "plugin_root_var $dir"
    [ -n "$(awk "$CALL_AWK" "$f" "$f")" ] && echo "client_call $dir"
    [ -n "$(awk "$DELEG_AWK" "$f")" ] && echo "delegation_unnamed $dir"
    if ! { [ -f "$exempt" ] && awk -F '\t' -v s="$dir" '!/^#/ && $1 == s { found = 1 } END { exit !found }' "$exempt"; }; then
      [ -n "$(awk -v names="$names" "$SLASH_AWK" "$f")" ] && echo "slash_hint $dir"
    fi
    out="$(LC_ALL=en_US.UTF-8 awk -v dir="$dir" "$FM_AWK" "$f")"
    printf '%s\n' "$out" | grep -v '^TIER' | grep -v '^$' | sed "s/\$/ $dir/"
    got="$(printf '%s\n' "$out" | awk -F '\t' '$1 == "TIER" { print $2 "\t" $3 }')"
    want="$(awk -F '\t' -v s="$dir" '/^#/ { next } $1 == s { print $2 "\t" $3 }' "$tiers")"
    if [ -z "$want" ]; then echo "tier_unlisted $dir"
    elif [ "$got" != "$want" ]; then echo "tier_mismatch $dir"; fi
  done
  awk -F '\t' '/^#/ || NF == 0 { next } { print $1 }' "$tiers" | while IFS= read -r s; do
    [ -f "$root/skills/$s/SKILL.md" ] || echo "tier_missing $s"
  done
  [ -e "$root/hooks" ] && echo "hooks_present hooks"
  [ -e "$root/tests/hook" ] && echo "hook_tests_present tests/hook"
  if [ -d "$root/scripts" ]; then
    (cd "$root" && find scripts -type f ! -path scripts/client-header.sh) | sed 's/^/scripts_present /'
  fi
  return 0
}

pass=0; fail=0
run_fixtures() {
  local d case want got
  for d in "$HERE"/fixtures/*/; do
    case="$(basename "$d")"
    want="$(grep -v '^$' "$d/expect" 2>/dev/null | LC_ALL=C sort -u)"
    got="$(check_tree "$d/plugin" "$d/tiers.tsv" | awk '{ print $1 }' | LC_ALL=C sort -u)"
    if [ "$got" = "$want" ]; then echo "PASS  fixture $case"; pass=$((pass + 1))
    else
      echo "FAIL  fixture $case"; echo "      want: $(echo $want)"; echo "      got:  $(echo $got)"; fail=$((fail + 1))
    fi
  done
}

run_fixtures
if [ "${1:-}" != "--fixtures" ]; then
  real="$(check_tree "$HERE/../.." "$HERE/tiers.tsv")"
  n="$(ls -d "$HERE"/../../skills/*/ | wc -l | tr -d ' ')"
  if [ -z "$real" ]; then echo "PASS  package: $n skills conform"; pass=$((pass + 1))
  else echo "FAIL  package"; printf '%s\n' "$real" | sed 's/^/      /'; fail=$((fail + 1)); fi
fi
echo "agentskills: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
