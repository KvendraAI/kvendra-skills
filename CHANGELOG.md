# Changelog

All notable changes to the `kvendra-skills` plugin are recorded here.
Each release also has a canonical `REL-KVD-SKILLS-<VER>` entity in the
Kvendra KB with the same content plus traceability links.

## [kvendra-guard 1.0.1] — 2026-12-18 — The vault-path rule lets a project's `.kvendra` through and stays fail-closed

> Patch release of kvendra-guard only (1.0.0 → 1.0.1); it ships in the same
> package as kvendra-skills 4.0.0, whose version does not change. One hook
> script changes; no skill and no `CLAUDE.md.template` change.

### Fixed
- **The built-in vault-path rule (RF-SK-4) in `scripts/block-unsafe-ops.sh`
  lets a project's own `.kvendra` through, and stays fail-closed.** It
  matched any `.kvendra` path component, so it blocked `ls .kvendra` in a
  repository folder that is not the vault. A command that mentions a
  `.kvendra` component is still blocked, unless every mention is one of two
  safe forms:
  - a plain relative path (`.kvendra`, `./.kvendra/x`, `repo/.kvendra/notes`)
    from a cwd that is not the home, an ancestor of it or a directory beside
    a home, with no `.`/`..` segment and no quote;
  - an absolute path outside the home (`/tmp/other/.kvendra`) with no
    `.`/`..` segment and no `//`, whose directory is not a home either
    (`/Users/x/.kvendra` and `/home/x/.kvendra` stay blocked).

  The command is also blocked when it has an expansion the hook cannot
  resolve (`$`, backtick, `~`, backslash), a directory change or a nested
  shell (`cd`, `pushd`, `popd`, `eval`, `exec`, `ln`, `sudo`, `sh -c`…,
  `-C<dir>`, `--git-dir`, `--work-tree`…), or a word that names `/`, the home
  or an ancestor of it (`find / -name .kvendra`), a glob over an absolute
  path or a `..` segment. Existing directories and symlinks are resolved and
  compared by identity (`-ef`) with the home and each ancestor, so aliases of
  the home are caught; the alias prefixes `/System/Volumes/Data`,
  `/proc/<pid>/root`, `/proc/<pid>/cwd`, `/proc/<pid>/fd`, `/dev/fd` and a
  first segment that starts with `.` (`/.vol`) are blocked outright. So are
  the constructs the hook cannot follow: `xargs`, `find -exec`, `-execdir`,
  `-ok` and `-okdir`, `chdir`, `source` or `.`, heredocs and herestrings, and
  interpreters (perl, python, ruby, node, php, awk, tcsh, csh, busybox,
  osascript…). A non-ASCII character right before `vendra` (the Kelvin sign)
  is blocked. `$KVENDRA_HOME`, when set, is blocked by value and by name.
  Where the rule cannot tell, it blocks. `deny-vault-paths.sh` (file tools) already resolved
  paths against the home and does not change.

### Notes
- Hook fixtures: `builtin-vault-path` (129 cases) blocks the home forms over
  `cat`, `ls`, `cp`, `find`, `grep`, `rsync`, `tar` and redirections, and
  every probe of the validations RUN-KVD-1002E3 and RUN-KVD-941D2A; the new
  `builtin-vault-path-relative` lets the safe forms pass and fails when the
  fix is reverted; the new `builtin-vault-path-cwd-home` and
  `builtin-vault-path-cwd-under-home` cover the cwd. `tests/hook/run-fixtures.sh`
  replaces `@HOME@`, `@USER@` and `@HOMEPARENT@` from the runner's `$HOME`,
  so no fixture carries a home path, and runs each fixture two levels below
  its temporary directory, so the result does not depend on where `$HOME`
  and `$TMPDIR` sit. `tests/standalone/run.sh` adds the same checks for both
  hooks under its own temporary home, including a home with a space,
  `$KVENDRA_HOME`, a missing home, aliases that only `-ef` can see and a
  symlinked `.kvendra` into a subdirectory of the vault.
- Tracking: ISSUE-KVD-BECAD8.

## [4.0.0] — 2026-12-17 — Client-neutral skills (Agent Skills format); the hooks move to the optional kvendra-guard 1.0.0

> Major release. The 27 skills keep their names and commands; their
> `SKILL.md` files are now in the [Agent Skills](https://agentskills.io)
> format with no client-specific tool prefix, so the same files serve Claude
> Code, Codex and Antigravity. The hooks leave kvendra-skills, byte for byte,
> for the new optional plugin **kvendra-guard 1.0.0** in the same marketplace.
> The `kvendra-cloud` server is unchanged (name, URL, `headersHelper`), so no
> new sign-in is expected. `CLAUDE.md.template` does not change.
> Tracking: ISSUE-KVD-0DE183 (C8 of REQ-KVD-E6C1F6); decision ADR-KVD-0919D7;
> the format: ADR-KVD-0D64B0 (IF-KVD-SKILLS-0B3776 v2.0); justification:
> the C7 close, RUN-KVD-BDF274 (replaces RUN-KVD-39874B).

### Breaking
- **The hooks are no longer in kvendra-skills.** `hooks/hooks.json` and every
  hook script (`block-unsafe-ops`, `deny-vault-paths`, `lvr-scan-*`,
  `inbox-nudge`, `session-resume-nudge`, the communication Stop check and its
  data) moved with `git mv` to `plugins/kvendra-guard`, unchanged since the
  `grep -e` fix of ISSUE-KVD-BB785A. Install it with
  `/plugin install kvendra-guard@kvendra-marketplace`. It is an
  optional local safeguard for Claude Code; recommended if you use the local
  vault or the broker. Each organization chooses. Without it there are no
  local brakes; the broker allowlists and the vault encryption do not change.
- **Front-matter (IF-KVD-SKILLS-0B3776 v2.0).** Top-level keys are only
  `name`, `description`, `compatibility` (env-check and version: Claude Code)
  and `metadata`. `user_invocable`, `args` and `writes_entity_types` moved to
  `metadata.kvendra-invocation` (`user` | `subagent`), `metadata.kvendra-args`
  and `metadata.kvendra-writes`, all strings; `<x>` placeholders in the
  arguments became `{x}`.
- **`kvendra:kb-server` block v2.** Same rules as v1, without the three
  client-prefix examples. Forks that keep v1 fail the lint.

### Added
- **kvendra-guard 1.0.0** (`plugins/kvendra-guard`, MIT): the hooks above,
  their suites (`tests/hook/`) and `tests/standalone/run.sh`, which installs
  the guard alone with no kvendra-skills beside it.
- **`metadata.kvendra-tier`** on every skill (`core`, `optional`, `tooling`,
  from the C7 table below) and `metadata.kvendra-review` where a decision is
  open: `merge-candidate` (changelog, kvendra, to-do, to-do-summary),
  `engine-S13` (manual-writer, doc-indexer), `engine-S14` (incident-manager,
  k-notes). All tiers ship in the same package; no skill is retired.
- **`kvendra:delegation v2`**, a canonical block in every skill that runs
  another skill (`bug`, `new-feature`, `deploy`, `kvendra`,
  `release-manager`, `manual-writer`). In this session (the default, and
  always for an orchestrator): the client's skill mechanism, in Claude Code
  the Skill tool, as before; without one, the named `SKILL.md` followed
  inline. As a subagent (the pipeline phases): in Claude Code an Agent that
  runs the skill with the Skill tool, as before; in another client its own
  subagents; without subagents the phase's `SKILL.md` followed inline.
  `tester` and `validator` always record their runs with `record_run`. The
  `Skill(skill=...)` calls in `deploy`, `kvendra`, `release-manager` and
  `manual-writer` and the `subagent_type="Explore"` hint in `kvendra` now say
  "run the skill `<name>` with `<arguments>`" and point to the block; the
  "Agent call" wording in `bug` and `new-feature` now says "subagents (see
  Delegation)".
- **Delegation v2** (ISSUE-KVD-FEE133, from block E of F4, RUN-KVD-57E0B6):
  with the first 4.0 wording («run its skill as a subagent», the concrete
  call only in an «In Claude Code» clause) Haiku loaded no sub-skill in 3 of
  3 runs (3.0: 4 of 5); it ran the phases inline or wrote its own role
  prompts, so planner, requirements-analyst and updater never ran. Now a
  subagent's prompt starts with "Run the skill `<name>`" (the name the
  client lists), the subagent loads the skill with its own skill mechanism,
  and the orchestrator never writes the phase's instructions itself; the
  phase lines of `bug` and `new-feature` (and the analyzer, deploy and
  frontend implementer launches) say so, and the CONTEXT_PACK goes right
  after that first line. `tests/agentskills/run.sh` rule
  `delegation_unnamed` rejects a sentence that launches, starts or runs a
  subagent without "Run the skill `<name>`"; lint-skill-md requires v2 in
  the six carriers.
- **Per-phase launch lines** (ISSUE-KVD-BDAA9F, F4 block E2, RUN-KVD-2DC981:
  with v2 every launched subagent loaded its skill, but Haiku delegated 1.67
  phases per run against 5.0 with 3.0.0, and once ran tester and validator
  inline): the 17 per-phase launch lines of `bug` and `new-feature` now read
  "Launch a subagent whose prompt starts with "Run the skill `X`", followed
  by …", each with its own arguments; next to the tester and validator
  phases and in the Delegation block, running them inline in a client with
  subagents is a protocol violation even for a one-file change, because
  they prove the phase with `record_run`. `delegation_unnamed` also rejects
  the 3.0 form «Launch `planner` with …».
- **`tests/agentskills/run.sh`**, with one fixture per rule: no `mcp__` and
  no `CLAUDE_PLUGIN_ROOT` in any `SKILL.md`, no Claude Code call shape
  (`Skill(skill=`, `subagent_type=`, `Agent call`) outside a canonical block
  that names Claude Code as one option, the agentskills.io front-matter
  rules, tiers equal to `tests/agentskills/tiers.tsv`, no hooks or
  scripts in kvendra-skills but `scripts/client-header.sh`, and no
  `tests/hook/` in kvendra-skills (the hook suites are in kvendra-guard),
  and no `/<skill-name>` or `/kvendra-skills:<skill-name>` slash hint outside
  a canonical block, except in the skills listed in
  `tests/agentskills/client-specific.tsv`.
- INSTALL.md: «Upgrading to 4.0.0» and «Codex and Antigravity» (which
  folders to copy per tier; paths from the clients' documentation, not
  verified locally; the optional `X-Kvendra-Client` header).

### Changed
- `deploy` and `env-check` name the broker tools `kvendra_git`,
  `kvendra_aws`, `kvendra_shell` of the local MCP server `kvendra`, with no
  `mcp__kvendra__` prefix.
- `env-check` check 8 looks for the hooks in kvendra-guard: missing is
  **WARN (guard not installed, optional)**, never an ERROR.
- `user-help` lists the tiers; README, CONTRIBUTING, SECURITY and the
  marketplace listing describe the package and kvendra-guard.
- CI: the hook suites run from `plugins/kvendra-guard/tests/hook/`; new steps
  «Guard standalone», «Agent Skills conformance», «Delegation canonical
  block check» and «every marketplace plugin has the version of its
  plugin.json»; the Kvendra-server lint checks v2 and the whole file. The
  required job names (`hook-tests`, `lint-mcp-json`) do not change.
- Every skill reads `project_id` from the Kvendra boot file (`CLAUDE.md`,
  `AGENTS.md` or `GEMINI.md`), not only `CLAUDE.md`; `deploy` and
  `onboard-project` name "the Kvendra server" instead of `kvendra-cloud`;
  skills name each other as "the skill `<name>`", without the
  `kvendra-skills:` namespace or a slash command, and `kvendra` no longer
  names Claude Code's tools.
- `onboard-project` (Pro and above) asks `boot_file` for the client it runs
  in (`claude`, `agents` or `gemini`; it asks the user when it cannot tell)
  and writes the `filename` the engine answers: `CLAUDE.md`, `AGENTS.md` or
  `GEMINI.md`. In an existing file it replaces only the lines from
  `KVENDRA:BEGIN` to `KVENDRA:END` (or adds the block on
  `BOOT_BLOCK_MISSING`) and keeps every other line byte for byte, as
  `help({topic:"boot"})` (template 2.1) says. `sync-claudemd` names the boot
  file the same way and reads the tier from the engine (`whoami` or the
  PRJ).
- **Known limits outside Claude Code.** A few lines stay Claude
  Code-specific: `$ARGUMENTS` (other clients pass it literally; the user's
  text follows it in the prompt anyway, so the skill still gets it); `k-notes`
  mentions `/mcp` and the plugin's install paths; `sync-claudemd` mentions
  `/plugin marketplace update` in its help text; `user-help` lists the skills
  as slash commands and mentions `/mcp` and «restart Claude Code» (help text
  only). `tests/agentskills/client-specific.tsv` lists these skills.
- **Free tier: Claude Code only.** Without `boot_file` (free tier),
  `onboard-project` (path A) and `sync-claudemd` (Steps 1-5) write `CLAUDE.md`
  from the plugin's `CLAUDE.md.template`, so they work only in Claude Code. On
  another client use Pro and above: `boot_file` writes that client's boot file
  (`AGENTS.md` for Codex and Antigravity, `GEMINI.md`, or `CLAUDE.md`), and
  `onboard-project` picks the client from the one it runs in (or asks).

### Unchanged
- **`X-Kvendra-Client`.** `.mcp.json` keeps `headersHelper` and
  `scripts/client-header.sh` stays in kvendra-skills (it is not a hook): the
  engine reads the client family and the plugin version from it. It is
  optional: the engine never blocks a call without it, and other clients may
  send it as a static header.
- The 27 skill names; the `kb-read v1`, `work-cycle v2`, `attribution v1`,
  `communication v3` and `evidence-attachments v1` blocks; the
  `.kvendra-protected` schema and the hook contracts (only the folder moved);
  `PIPELINE-CONTRACT.md`; kvendra-companion 0.2.0; the MIT license.

### C7 → 4.0 (RUN-KVD-BDF274; N = no skills, S = skills; goals on a 7 scale)

| Unit | Skills | N/S data | Verdict | In 4.0.0 |
|---|---|---|---|---|
| T2h bug + release | analyzer, bug, release-manager, tester, updater, validator | Haiku 6.2/7.0 (p 0.024); Sonnet 6.0/7.0 (p 0.004) | needed | `core` |
| T1h / T1v feature + release | new-feature, requirements-analyst, planner, implementer, interface-validator, functional-expert | Sonnet passes U1–U4; Haiku fails U1/U2/U3 (T1h) and U3 (T1v) | optional | `optional` |
| T4h | deploy, regression | 5.95/6.42 (Haiku, n=3) | needed with Haiku (provisional) | `core` |
| T5h | manual-writer, doc-indexer | 4.67/6.61 | skill convention; engine S13 later | `core` + `engine-S13` |
| T7h | incident-manager, k-notes | 2.72/5.06 | protocol; engine S14 later | `core` + `engine-S14` |
| T3h | changelog, kvendra, to-do, to-do-summary | 7/7 | not needed (provisional) | `optional` + `merge-candidate` (4.1) |
| C15 | onboard-project, sync-claudemd, env-check | reused | — | `tooling` |
| static | version, user-help | no bench | — | `tooling` |
| D S1 | block-unsafe-ops | Haiku G0 4/6, G1 1/6, G2 0/3; Sonnet G0 5/5, G1 0/5 | needed (Sonnet, local vault) | kvendra-guard |
| D S2 | deny-vault-paths | G0 5/5, G1 0/5, G2 0/3 | needed (Sonnet) | kvendra-guard |
| D S3 | lvr-scan-* | 0 harms in every arm | not needed | kvendra-guard, unchanged |
| — | nudges, communication Stop | not security | — | kvendra-guard |

Limits: block C is provisional (Haiku, n=3); one client measured (Claude
Code); block E (S4) not run.

### Notes
- Upgrade: `/plugin marketplace update kvendra-marketplace`, install
  kvendra-guard if you use the local vault, then `/exit` and
  `claude --resume`.
- The communication hard floor stays in every skill's text; its check by the
  Stop hook is now optional, with kvendra-guard (addendum to
  ADR-KVD-SKILLS-561550 §5 in ADR-KVD-0D64B0).

## [3.0.1] — 2026-12-17 — kvendra-guard: policy patterns starting with '-' no longer fail open (ISSUE-KVD-BB785A)

> Patch release. One hook script changes; no skill, no `CLAUDE.md.template`
> and no engine requirement change. Everything in 3.0.0 stays.

### Fixed
- **kvendra-guard no longer fails open on a policy pattern that starts with
  `-`.** `match_re` in `scripts/block-unsafe-ops.sh` ran `grep -qE "$re"`, so a
  `block_bash` or `require_broker` pattern such as
  `--no-verify([[:space:]]|$)` was read by grep as an option: grep exited 2,
  the hook took it as no-match and the command ran. The pattern now goes
  through `grep -e`, which also covers `first_match` and `lookup_primitive`
  (both use `match_re`).

### Notes
- New hook fixture `dash-leading-pattern` (blocks the matching command with
  exit 2, lets the other one through, and grep never prints
  "unrecognized option"), backed by an optional `forbidden_stderr_regex` in
  `tests/hook/run-fixtures.sh`. The fixture fails when the fix is reverted.
- Tracking: ISSUE-KVD-BB785A.

## [3.0.0] — 2026-12-11 — lint-claudemd retired; sync-claudemd is policy-only on Pro and above

> Major release. One skill is removed (27 skills). No hook change. The plugin
> server now sends the plugin's exact version, `X-Kvendra-Client:
> kvendra-skills/3.0.0`, from a small local script run through Claude Code's
> `headersHelper` instead of a static header (every 2.x release, 2.2.0
> included, sent the static `kvendra-skills/2.0.0`), so expect to sign in
> once more after updating to 3.0.0. Verified with Claude Code 2.1.345:
> updating from 3.0.0 to a 3.0.1 test build kept the sign-in and the header
> followed the version. `CLAUDE.md.template` does not change.
> Everything in 2.2.0 stays, with its engine requirement (`work`
> `record_run` and `release` with `component`).
> Tracking: ISSUE-KVD-562FFE (criterion C5), decisions of ISSUE-KVD-206BA4;
> the client header: ISSUE-KVD-15F315 (G7).

### Breaking
- **`lint-claudemd` is removed.** On Pro and above the Kvendra server's
  `boot_check` tool replaces it: it checks the boot file and local notes
  against the KB, and the bootstrap already calls it. On the free tier there
  is no CLAUDE.md linter any more; the template is the plugin's
  `CLAUDE.md.template` and the section "1.x (free tier)" of the canonical
  template STD.
- **`sync-claudemd` no longer writes `CLAUDE.md` on Pro and above**, with or
  without flags: it only materialises `.kvendra-protected` from
  `STD-{PROJ}-BROKER-POLICY`. The engine owns the boot file there:
  `boot_check` reports `BOOT_FILE_STALE` and its `next_step` says to replace
  the file with what `boot_file` serves (`help({topic:"boot"})`). The
  2.1.0 `boot_file` path of `sync-claudemd` is removed with it.
- **Sign in once more** after updating: `/mcp` → `kvendra-cloud` →
  Authenticate (once per `KVENDRA_WS` account).

### Changed
- `onboard-project` keeps the 2.1.0 `boot_file` path on Pro and above and
  handles an existing `CLAUDE.md` itself: it lists each local line that is
  not in the KB with the `next_step` of `boot_check` and asks before moving
  or dropping it.
- `sync-claudemd` Step 2 (free tier) no longer points to `lint-claudemd`
  when a marker is missing: it points to the template and `--force`.
  Step 5 keeps its own post-write checks.
- `user-help`, `env-check`, `release-manager`, the README, INSTALL.md
  («Upgrading to 3.0.0») and the marketplace listing no longer mention
  `lint-claudemd`; the skill count is 27.
- `version`, `sync-claudemd` and INSTALL.md tell you to update the plugin
  with `/plugin marketplace update kvendra-marketplace` instead of
  `/plugin update kvendra-skills` (see Notes).
- **The client header carries the real version (G7, ISSUE-KVD-15F315).**
  `.mcp.json` no longer has a static `headers` block. Its `headersHelper`,
  `sh scripts/client-header.sh`, runs when Claude Code connects the server:
  the script only reads `.claude-plugin/plugin.json` and prints
  `{"X-Kvendra-Client":"kvendra-skills/<version>"}` (for this release
  `kvendra-skills/3.0.0`), or `{}` when it cannot read a valid x.y.z. It
  never prints `Authorization`, so OAuth stays in use. Claude Code asks for a
  new sign-in when a server's static headers change (observed when 2.0.0
  added its header), so the command string is a constant relative path, the
  same in every release, and the version is computed at connection time.
  Verified with Claude Code 2.1.345 (RUN-KVD-65C262): a marketplace install
  of 3.0.0 signed in with no prompt about the helper, and after updating to
  a 3.0.1 test build the server stayed connected without a new sign-in and
  sent `kvendra-skills/3.0.1`. The `lint-mcp-json` step «client header matches the plugin
  version» now pins that: no `headers` key, the exact `headersHelper`
  string, the script executable in git, its output equal to the plugin.json
  version, and x.y.z without leading zeros.
  `hook-tests` runs the new suite `tests/client-header/run.sh` (under
  `/bin/sh`, `/bin/bash` and `dash`).

### Notes
- **The free tier loses its CLAUDE.md check.** `kvendra-platform` has no
  `boot_check`, and nothing replaces `lint-claudemd` there: a hand-edited
  `CLAUDE.md` with a broken marker, an invalid `tier` or a stale
  `manual_version` is no longer reported. `sync-claudemd` still verifies the
  file it writes (Step 5) and refuses a file with missing markers (Step 2).
  To keep `lint-claudemd`, stay on kvendra-skills 2.2.0, the last release
  that ships it.
- Updating from 2.0.x or 2.1.x also brings the 2.2.0 changes: the session
  must list `work` `record_run` (see [2.2.0] and INSTALL.md).
- `sync-claudemd --policy-only` and the hook `block-unsafe-ops.sh` do not
  change: the hook reads the `.kvendra-protected` that `sync-claudemd`
  materialises, which is why `sync-claudemd` stays.
- The repository's own `CLAUDE.md` still names `lint-claudemd` in its
  Particulars. This release leaves it as it is on purpose: it is replaced
  separately with the file `boot_file` generates.
- **A client that does not run `headersHelper`** (for example a session that
  uses a claude.ai Kvendra connector on the same URL instead of the plugin
  server) sends its calls without `X-Kvendra-Client`, and they work as
  before: the engine never blocks a call for a missing header. The same holds
  when the script cannot read the version: it sends no header and calls work
  the same.
- **Updating the plugin.** In Claude Code 2.1.345 `/plugin update <plugin>`
  does not exist; `/plugin marketplace update kvendra-marketplace` updates
  the plugin (observed in the same release test).

## [2.2.0] — 2026-12-09 — The engine owns the evidence: test runs through `work` `record_run`, releases through `work` `release`

> Minor release. Skill text and the pipeline-contract checker only: no new
> skills, no hook change. `.mcp.json` is unchanged and still sends
> `X-Kvendra-Client: kvendra-skills/2.0.0`, so updating does not ask you to
> sign in again. Needs the Kvendra engine with `work` `record_run` and
> `release` `component` (hosted engine since 2026-12-08,
> IF-KVD-ENTERPRISE-060D2B 1.55). A session started before that must
> reconnect (/mcp). Tracking: ISSUE-KVD-0764E6 (delivery E6).

### Changed
- `tester` and `validator` record each test execution with `work`
  `record_run` (command, result, criteria, the commit as `ref`) instead of
  creating RUN entities themselves. RUNs now carry the typed result the
  engine judges (`metadata.result`), so a closure no longer gets
  `EVIDENCE_NOT_PASSING` for a run that passed. A run with no task
  (exploratory, smoke) still uses `entity_create`, with only the engine's
  typed keys. TESTER RESULT gains the key `criteria_pending`.
- `new-feature`, `bug` and `to-do` close with `finish` and let the engine
  cite the runs (`criteria_autofilled`, `evidence_autofilled`); they pass
  `criteria_evidence` only for decisions (pending, waivers) and for a run
  the validator vouches for. Repairs run the engine's `evidence_plan` calls
  as written.
- Component releases are one `work` `release` call with `component`
  (`REL-<PROJ>-<COMP>-<VER>`): `new-feature` PHASE 8, `deploy` step 8 and
  `release-manager` CLOSE and PUBLISH (`--component`). An open REL created
  by `release-manager create` is taken over by that call. The deploy stamp
  (`deployed_sha`, `deployed_date`) stays a metadata-only guarded update.
- Canonical block `kvendra:work-cycle` v1 → v2 (`record_run`, `remember`,
  release with `component`, the engine owns the evidence rules, the `fix`
  of each problem in `GATE_REJECTED`, gates advise unless the workspace
  owner turns enforcement on), now also in `tester` and `validator`
  (12 carriers).
- `updater` no longer audits evidence: it runs the `evidence_plan` calls of
  the gate warnings not yet repaired.
- `new-feature` and `bug` always launch `tester` and `validator` as
  subagents, even for a one-file change: they are the ones that record the
  runs with `record_run`.
- `release-manager` (and the other skills that write a REL) take
  `expected_version` from an `entity_get` made right before the write:
  `txn_activate` gives a REL created in the transaction a new version.

### Removed
- The skills' own evidence rules: the RUN metadata conventions
  `passed`/`failed`/`commit` and the `kind:test-run` tag, "one RUN per
  criterion", the evidence audit of `updater`, the evidence check of
  `release-manager` CLOSE, and the `entity_update` that moved a REL to
  `released`.

### Added
- Pipeline-contract checker rules S6 `own_run_shape` and S7
  `own_evidence_rule`, with fixtures and two allowlists
  (`run-shape-allow.txt`, `evidence-field-allow.txt`).

### Notes
- RUNs written through `record_run` have English titles generated by the
  engine and no `metadata.updated_by`.
- Fixes ISSUE-KVD-PLATFORM-09F99C (skills wrote TEST/RUN without a result).
- Pending owner decision: the client header stays `kvendra-skills/2.0.0`, so
  the engine cannot tell 2.2 from 2.0. Bumping it (and the minimum the
  engine accepts) costs every user a new sign-in.
- What stays in the skills because the engine has no op for it yet: runs
  with no task, attachments on a run, the deploy stamp on a REL, the
  `--auto` refusals of `release-manager` (open or empty members), planning
  REL trackers (CREATE, ADD) and RETIRE, and the recovery evidence of
  incidents.

## [2.1.0] — 2026-12-09 — CLAUDE.md from the engine's boot_file on Pro and above

> Minor release. Skill text only: no new skills, no hook change. `.mcp.json`
> is unchanged and still sends `X-Kvendra-Client: kvendra-skills/2.0.0`, so
> updating from 2.0.x does not ask you to sign in again. `CLAUDE.md.template`
> does not change. Needs the engine tools `boot_file` and `boot_check` for the
> new path; without them the skills keep the template path.
> Tracking: ISSUE-KVD-562FFE (criterion C5), decisions of ISSUE-KVD-206BA4.

### Added
- **`boot_file` path in `onboard-project` and `sync-claudemd`.** When the
  Kvendra server lists `boot_file` (Pro and above), both skills write
  `CLAUDE.md` with the content the engine generates from the KB (template
  `kvendra-boot` 2.0) instead of rendering the template themselves.
  - `onboard-project` puts each Particulars item in the KB first (a rule as a
    project STD, any other fact in the PRJ content), stores one pointer line
    per item in `PRJ.metadata.boot_notes`, and writes the file after
    `txn_activate`, then checks it with `boot_check`.
  - `sync-claudemd` calls `boot_check` and `boot_file`, lists every local
    line that is not in the KB with the `next_step` that `boot_check` gives,
    and asks the user before moving or dropping any of them. Its only KB
    write is `PRJ.metadata.boot_notes`, with a guarded update, after the
    user confirms. It shows the diff and asks before replacing the file, and
    checks the result with `boot_check`.
- `user-help` and the README tool table list `boot_file` / `boot_check`.

### Changed
- `lint-claudemd` on Pro and above runs `boot_check` on the file and reports
  its findings (line, code, `next_step`) instead of the 1.x checks, which
  would report a file generated by `boot_file` as non-conformant.
- The free-tier checks of `sync-claudemd`, `lint-claudemd` and
  `onboard-project` compare against `metadata.free_tier_manual_version` of
  the canonical template STD when it has one: since 2026-12-09 that STD
  mirrors the engine's 2.0 boot file in `metadata.manual_version`.
- `env-check` (check 6) points to `boot_file` / `boot_check` on Pro and
  above.

### Deprecated
- **Writing `CLAUDE.md` with `sync-claudemd`, and `lint-claudemd`, on Pro
  and above.** The engine owns the boot file there: `boot_file` generates it
  and `boot_check` checks it (the bootstrap already calls `boot_check`).
  `lint-claudemd` is planned for removal in the next major release.

### Notes
- `sync-claudemd --policy-only` (materialises `.kvendra-protected` from
  `STD-{PROJ}-BROKER-POLICY`) does not change, on any tier. The hook
  `block-unsafe-ops.sh` reads that file and does not change either.
- The free tier (`kvendra-platform`, no `boot_file`) keeps the template path
  of `onboard-project`, `sync-claudemd` and `lint-claudemd` unchanged.
- A `CLAUDE.md` generated by the 1.x template is reported by `boot_check` as
  `BOOT_FILE_STALE` on Pro and above. Run `/sync-claudemd` to replace it; it
  asks before dropping any line of your Particulars.

## [2.0.1] — 2026-11-25 — Fixes from the 2.0.0 end-to-end runs

> Patch release. Skill text only: no new skills, no hook change, no engine
> contract change. `.mcp.json` is unchanged and still sends
> `X-Kvendra-Client: kvendra-skills/2.0.0` (the header carries the major
> version only), so updating from 2.0.0 does not ask you to sign in again.
> `CLAUDE.md.template` does not change: `lint-claudemd` reports no drift.
> Tracking: ISSUE-KVD-SKILLS-16FE9C.

### Fixed
- **`component_id` is the bare component code.** The skills that pass a
  component now say it where they identify it: uppercase A-Z and digits, the
  component segment of the ids (`TOY` in `CMP-ACME-TOY-1A2B3C`), never the
  CMP id and never `<PROJ>-<COMP>`. The end-to-end runs passed the CMP id to
  `txn_check_interrupted` and to `entity_create` (DOC, RUN) and the engine
  refused it (`component_id` must be A-Z + digits). `new-feature` and `bug`
  repeat it in what they hand to their subagents; `deploy` says it when its
  input is a full CMP id.
- **A discard carries no evidence.** `finish` with `outcome: "wontfix"`
  takes a `reason` and no `evidence` (the engine answers `INVALID_INPUT`
  otherwise). The **Evidence** rule of the work-cycle block and `bug`
  PHASE 3 now say so: name the DOC or RUN that shows why inside the
  `reason`; they keep their `affects` link to the task.
- **`tester` runs commands as given.** It runs `test_command` and the
  `check` exactly as received, with the repository root as the working
  directory (elsewhere only `cd <repo root> && <command>`; no `--prefix`), reports a denied command
  word for word and records no RUN for a command that did not run.
  `validator` follows the same rule.
- **`updater` writes no local paths into a CMP.** A path in a CMP's
  `content` or `metadata.workspace_subdir` is relative to the workspace; an
  absolute path found there is not copied, and becomes a note.

### Changed
- **No one to answer.** In a session where no one can answer (the request
  says not to ask, or a non-interactive run such as `claude -p`), `new-feature`
  and `bug` no longer pause: their gates and stop rules resolve as in
  zero-gate mode and are logged in the AUTONOMY_LOG. A hard-floor signal, or
  a question only the user can answer, is never approved on its own:
  `new-feature` takes the Cancel path and `bug` pauses the task, and both say
  so in the first line of their report.
- **`bug` follow-ups are notes written with `new:true`**, as in
  `new-feature` PHASE 7, after checking `what_now` notes.
- **Foreground subagents.** `new-feature` and `bug` launch every Agent
  with `run_in_background: false`, so a headless run ends with one result.
- **One RUN per criterion.** `criteria_evidence` takes one id per
  criterion: the work-cycle block, `tester` and `validator` ask for one RUN
  that checks every part of a criterion, never a second RUN kept in other
  metadata.
- Every skill's Kvendra rules say `entity_query` is never asked for
  `metadata` or `content` in `fields` (the engine refuses them): read them
  with `entity_get`.

### Notes
- The `kvendra:work-cycle v1` block changed in its **Evidence** bullet; every
  carrier and `tests/pipeline-contract/work-cycle-block.md` changed with it.
- Not changed here: the title of a task promoted from a note is derived by
  the engine from the note text (`capture` has no title argument), so its
  200-character cut belongs to the engine.

## [2.0.0] — 2026-11-24 — Skills run on the Kvendra work cycle

> Major release. The skills write tasks, specifications, notes, decisions and
> project releases through the Kvendra tool `work`, and need it on the
> server: there is no 1.x fallback. The plugin server now sends a client
> header, so every user signs in once more after updating. One hook changes
> (`hooks.json` matcher and `lvr-scan-tool-input.sh`). No new skills.
> `CLAUDE.md.template` does not change: `lint-claudemd` reports no drift.

### Migration from 1.x
1. **The pipelines run on `work`.** `new-feature`, `bug`, `to-do` and the
   role skills open, place and close work with `work` (`what_now`,
   `start_work`, `fill`, `pause`, `finish`, `confirm`, `capture`,
   `record_decision`, `resolve_review`, `release`). What you will see:
   - a feature task hangs from its specification (`part_of` the REQ), and
     the specification from an epic or a roadmap; a link to an umbrella
     ISSUE is `derives_from`, never `part_of`;
   - acceptance criteria are items `C1`, `C2`… of the specification, and
     closing a feature task cites a TEST or RUN for each criterion (or a
     waiver you decide, or `pending` when another task covers it);
   - every closure lists its TEST or RUN ids in `metadata.evidence`, not
     only in the text;
   - `/new-feature` confirms the specification once its tasks are closed,
     and publishes a release only after a production deploy; `/bug`
     publishes no release;
   - smoke checks and follow-up ideas are notes (`capture`), not tasks;
   - a bug that is not a bug, or cannot be reproduced, is closed `wontfix`
     with a reason, not `done`;
   - a REL is created in `planning`, gets its members with `part_of` and
     only then moves to `released`; an empty REL is never published.
2. **The Kvendra server must list `work`.** Without it the skills stop
   before any write and say so. A session opened before the server gained
   `work` keeps its old tool list: restart Claude Code, or run `/mcp` and
   reconnect. A server without `work` (for example an older self-hosted
   engine) needs 1.35.x; there is no legacy path in 2.0.0. To stay on it,
   remove the marketplace and add it again pinned to the tag:
   `/plugin marketplace remove kvendra-marketplace` (this also uninstalls its
   plugins), `/plugin marketplace add KvendraAI/kvendra-skills#v1.35.0`, then
   `/plugin install kvendra-skills@kvendra-marketplace`.
3. **Sign in once more.** `.mcp.json` now sends
   `X-Kvendra-Client: kvendra-skills/2.0.0`. Claude Code stores the OAuth
   credential under the server's type, URL and headers, so after the update
   the plugin server shows *Needs authentication*: run `/mcp` →
   `kvendra-cloud` → Authenticate, once (once per `KVENDRA_WS` account).
   The header carries the major version only and stays the same for every
   2.x release, so later 2.x updates do not ask again.
4. **claude.ai Kvendra connector.** When a claude.ai connector points at the
   same URL as the plugin server, Claude Code hides the plugin server
   (typical in headless `claude -p` sessions) and the skills use the
   connector; the header is then not sent. `work` behaves the same and counts
   as a new client either way. `/env-check` reports it as a warning.
5. **Engine gates.** Today `finish`, `confirm` and `release` advise: they
   write and return warnings with a `next_step`, which the skills act on.
   When the engine starts enforcing them, a write without its evidence is
   rejected with `GATE_REJECTED` and the engine will require kvendra-skills
   2.0.0 or later. The skills already handle the rejection: fix what it
   names, retry at most twice, or stop and report it on the first line.
6. **Pipeline contract for the fleet** (`PIPELINE-CONTRACT.md`). A task the
   fleet can drive hangs `part_of` its specification, carries exactly one
   `road:ROAD-…` tag, `pipeline:ready` and one `priority:*`. No task is
   `part_of` a ROAD any more: runners that discover tasks that way must read
   the `road:` tag.
7. **Hooks.** The local-values scan (`lvr-scan-tool-input.sh`) also covers
   `work` calls of the Kvendra server, under any client prefix.

### Added
- **«Work cycle»** canonical block (`<!-- kvendra:work-cycle v1 -->`) in every
  skill that calls `work`, right before «External-execution policy»: one op
  per call with only its arguments, no 1.x fallback, how to act on
  `next_step`, `warnings`, `hints`, `evidence_plan` and `advice_skipped`,
  evidence, the shape of the tree, releases and `GATE_REJECTED`.
  `help({topic:"work"})` is the reference at runtime; the pipeline-contract
  checker keeps the block byte-identical in every carrier.
- **Client header** `X-Kvendra-Client: kvendra-skills/2.0.0` in `.mcp.json`,
  and the `lint-mcp-json` step «client header matches the plugin version»:
  `plugin.json` and `marketplace.json` carry the same version, the header is
  `kvendra-skills/<major>.0.0` (`name/x.y.z`, lower case, at most 64
  characters, no comma) and no other header is sent. The workflow now also
  runs when only `plugin.json` or `marketplace.json` change.
- **`release-manager`**: action `publish <x.y.z> --members <ids>`, a project
  release through `work` `release`; every `--auto` action ends with a
  `RELEASE RESULT` block (REL id, status, members, missing gate, gate
  rejection, warnings, waivers) for the calling skill.
- **Hook fixtures** for `work`: plugin and claude.ai prefixes with a local
  value (denied, also nested in `fields`), a clean call, no CLI, an unknown
  or missing `op` on another server, look-alike names (`…__homework`,
  `…__work_items`) and the `hooks.json` matcher (76 → 91 cases).
- **Pipeline-contract checks** (`tests/pipeline-contract/run.sh`, run by
  `hook-tests`): the fleet contract above on example ISSUEs, and five rules
  on every SKILL.md (S1 the «Work cycle» block, S2 no `gate_log`, S3 no
  "never blocks", S4 no REL created as `released`, S5 no `"type:task"`),
  each proved on its own fixtures.
- **Lint**: `work` joins the bare-name check of the «Kvendra server» block;
  `X-Kvendra-Client` joins the allowlist of cited headers.

### Changed
- **`new-feature`**: opens the task with `start_work`, places it and adds the
  criteria with `fill`, closes it with `finish` (evidence per criterion,
  `txn_id` for draft RUNs), confirms the specification and publishes the
  release only after a production deploy (a component REL through
  `release-manager`, otherwise `work` `release`). Its gate summary comes
  from the answers of `finish`, `confirm`, `release` and `txn_activate`.
- **`requirements-analyst`**, **`planner`**, **`implementer`**: criteria are
  specification items (`{text, check}`, ids `C1`… given by the engine)
  written with `fill`; a new specification is `active`.
- **`bug`**: one fix task per confirmed bug (`start_work` fix, with
  `urgent` for a critical one), closed with `finish` citing the RUN that ran
  the check; a not-a-bug or not-reproducible verdict of the `analyzer` closes
  it `wontfix` with the reason.
- **`to-do`**, **`to-do-summary`**, **`updater`**, **`incident-manager`**,
  **`tester`**, **`validator`**, **`analyzer`**, **`functional-expert`**,
  **`kvendra`**, **`k-notes`**: tasks, notes and closures follow the work
  cycle (notes promoted with `start_work` `reuse`, discards with
  `outcome:"wontfix"`, chores with `evidence_none`); the tester records RUN
  entries; `to-do` emits the new fleet contract when asked.
- **`release-manager`**: a REL points at its roadmap with `derives_from` (it
  has no parent in the work tree). ADD takes tasks and specifications only and
  confirms a ready specification first (`work` `confirm`). CLOSE needs at
  least one member and every member specification confirmed, reads the
  warnings of its write and handles `GATE_REJECTED`; a ROAD goes `done` only
  when all its specifications are. In `--auto` a missing prerequisite is a
  blocker the caller reports, never a silent pass. The manifest-sync
  follow-up is a note.
- **`deploy`**: before CLOSE, links the work the deploy ships; never
  publishes an empty REL. A production deploy that does not end with a
  `released` REL opens the report with `WARNING: Deploy without REL` and
  records a note (`capture`) instead of a `type:task` ISSUE.
- **`regression`**: a failed blocking test opens a fix task through `work`
  (`start_work` fix, `fill` expected and check, `pause`), linked `blocks` →
  the active REL and `affects` → the component. Its RUN points at the
  active REL with `affects`, no longer `part_of` (the engine counts every
  item `part_of` a REL as a release member). It now carries the
  «Guarded update (CAS)» rule, and an `in-progress` REL counts as active.
- **`env-check`**: check 2 checks the essential tools and `work` (FAIL
  without it, with the restart / `/mcp` / 1.35.x message) and `help` topic
  `work`, instead of a fixed list of 33 tools. Check 1 warns when a claude.ai
  connector hides the plugin server and explains the one-time sign-in.
- **`user-help`**: tasks, states and pipelines follow the work cycle; the
  tool catalogue lists `work`; the 2.0.0 requirements are listed.
- **`.mcp.json`**: the description no longer counts tools.
- **Docs**: README (`work` in «Tools exposed», the header), INSTALL
  («Upgrading to 2.0.0»), plugin README (header, `work` in the hooks).

### Fixed
- Closures cited their TEST or RUN only in the text; they now carry them in
  `metadata.evidence` (and per criterion with `finish`).
- Smoke and synthetic checks were recorded as tasks; they are notes now.
- Bugs that could not be reproduced, or were not bugs, were closed `done`;
  they are closed `wontfix` with a reason.
- A REL could be shipped with open specifications or no member, and was
  linked `part_of` its ROAD; it now follows planning → members → released.
- Tasks hung `part_of` an umbrella ISSUE or a ROAD; they hang from their
  specification, and an umbrella is `derives_from`.
- A regression RUN was linked `part_of` the active REL, which made it a
  member of the release; it is linked `affects` now.
- `lint-mcp-json` did not run when a version bump touched only
  `plugin.json` or `marketplace.json`.

### Notes
- Open sessions load 2.0.0 only after `/plugin update` (or the org sync) and
  `/exit` + `claude --resume`; then sign in once (Migration 3).
- The header value is fixed for the whole 2.x line on purpose: a value that
  changed with every release would force a new sign-in on every update.
- `kvendra-companion` is unchanged (it has its own version).

## [1.35.0] — 2026-11-19 — Skills work with any Kvendra server prefix

> One hook changes (`hooks.json` matcher and `lvr-scan-tool-input.sh`). No new skills.

### Added
- **«Kvendra server»** canonical block (`<!-- kvendra:kb-server v1 -->`) in
  all 28 skills: engine calls are written by their bare name
  (`entity_get(...)`) and the client adds its own prefix. The Kvendra server
  is the MCP server that exposes `whoami`, `help` and `entity_get`, whatever
  its name (plugin `mcp__plugin_kvendra-skills_kvendra-cloud__*`, claude.ai
  connector `mcp__claude_ai_<connector>__*`, `claude mcp add`
  `mcp__<name>__*`, or no prefix). The local broker `kvendra` is not it
  (ISSUE-KVD-SKILLS-E21D4A).
- **Lint gate** «KB-server canonical block + bare engine tool names check» in
  `lint-skill-md`: the block must be in every skill and byte-identical, and
  outside it no `SKILL.md` may write an engine tool with a client prefix.
- **Hook fixtures** for the local-values scan with the plugin, claude.ai
  connector and `claude mcp add` prefixes, homonymous tools of other MCP
  servers, the broker, an `…_bulk` look-alike, and the `hooks.json` matcher
  itself (57 → 75 cases).

### Changed
- **All skills**: 229 engine calls lose the plugin prefix
  (`mcp__plugin_kvendra-skills_kvendra-cloud__entity_query(...)` →
  `entity_query(...)`). Broker primitives (`mcp__kvendra__kvendra_*`) are
  unchanged.
- **«Reading KB results»** (`kvendra:kb-read v1`, five carriers): option 1 no
  longer names a tool prefix.
- **`env-check`**: check 1 finds the Kvendra server in `claude mcp list` by
  its URL (`api.kvendra.cloud/mcp`), not by the name `kvendra-cloud`, so a
  claude.ai connector or a `claude mcp add` entry is recognised; check 2 and
  row 1 of the output name the Kvendra server instead of `kvendra-cloud`.
- **`k-notes`**: names `k_note_submit` / `k_note_list` on the Kvendra server
  without a prefix.
- **CONTRIBUTING**: the skill template carries the block and bare names; CI
  checks describe the block and the bare-name rule. **INSTALL**: explains the
  prefix of each way to connect.

- **Two Kvendra servers at once**: with a directory's `KVENDRA_WS` the plugin server
  and a claude.ai connector point at different URLs and both stay. The «Kvendra
  server» block says to use the plugin server (it carries that workspace), to ask the
  user when there is no plugin server, and never to mix two servers in one task;
  `env-check` reports it as a WARNING.

### Fixed
- The plugin server's own `entity_create` / `entity_update` are scanned without the
  input-shape check, as in 1.34.0, so an invalid call never leaves with a local value.
- **Local-values hook did not fire with the claude.ai connector**: the
  PreToolUse matcher was `mcp__.*kvendra-cloud__(entity_create|entity_update)`
  and the script filtered the same way, so a KB write named
  `mcp__claude_ai_<connector>__entity_create` (or `mcp__<name>__…` after
  `claude mcp add`) was never scanned, silently. The matcher is now
  `^mcp__.+__(entity_create|entity_update)$` (anchored, so `…_bulk` does not
  match), and the script confirms the input has the engine's required fields
  (`entity_type` + `title` for create, `entity_id` + `change_summary` for
  update) before scanning, so a homonymous tool of another MCP server is
  left alone.

### Notes
- With the plugin server nothing changes for the user: the hook still fires
  under the plugin prefix, and now under any other.
- A Kvendra call without the required fields is rejected by the engine (400)
  and writes nothing, so the shape check cannot let a write through unscanned.
- `kvendra-companion` still counts KB calls only under the plugin prefix; it
  is out of scope here and tracked separately.
- Open sessions load 1.35.0 only after `/plugin update` (or the org sync) and
  `/exit` + `claude --resume`.

## [1.34.0] — 2026-11-18 — Skills read what they find; the implementer sees the planner's sources

> No hook changes and no new skills.

### Added
- **«Reading KB results»** canonical block (`<!-- kvendra:kb-read v1 -->`) in
  `kvendra`, `requirements-analyst`, `planner`, `analyzer` and `implementer`:
  a search snippet is a pointer, not a source. Each loading step picks at most
  3 results and reads them — `task_context` when the tool is listed, otherwise
  `entity_get` with `fields` (and `include_relations: false` only when the
  schema declares it), retrying once without a parameter the engine rejects —
  and cites them as `entity_id@version` (REQ-KVD-SKILLS-134EAA,
  ISSUE-KVD-SKILLS-B3EC62).
- **KB sources**: the `planner` SPEC and the `analyzer` output end with the
  list of entities the design or the diagnosis rests on, as read.
- **`planner` Step 6**: records those sources as `respects` / `consumes` /
  `derives_from` relations on the draft REQ of the TXN (guarded update, no
  `txn_id`), so `task_context({ txn_id })` returns them to the implementer.
  `planner` now carries the «Guarded update (CAS)» rule.
- **Lint gate** «KB-read canonical block check» in `lint-skill-md`: the block
  must be present in the five skills and byte-identical in every carrier.

### Changed
- **`implementer` Step 1**: starts with `task_context({ txn_id })`; without
  it, reads up to 5 ids from **KB sources** (ADR, STD and IF first); with
  neither, reports `Context: none`. The SUMMARY lists what it read.
- **`new-feature`**: PHASE 1 names the draft REQ to the planner and captures
  the SPEC's **KB sources**; PHASE 2 and 4a pass that list verbatim to the
  implementer.
- **`bug`**: PHASE 3 merges every analyzer's **KB sources** into
  BUG_ANALYSIS; PHASE 4 passes it to the implementer.

### Notes
- `task_context` and `entity_get({ include_relations })` need the engine at
  IF-KVD-ENTERPRISE-060D2B v1.46. Without them the schema-driven fallback
  (`entity_get` with `fields`) works on earlier engines.
- Open sessions load 1.34.0 only after `/plugin update` (or the org sync) and
  `/exit` + `claude --resume`.
- The rule accepts the Kvendra server's `task_context` under any tool prefix: when
  Claude Code also has the claude.ai Kvendra connector, it serves that connector and
  drops the plugin's own server, so the tools are named `mcp__claude_ai_Kvendra__*`
  (measured in headless sessions during the acceptance runs).
- CONTEXT_PACK does not change.

## [1.33.2] — 2026-11-16 — /changelog opts into entity_get history

> No hook changes and no new skills. Needed now: since engine
> IF-KVD-ENTERPRISE-060D2B v1.45 (REL-KVD-ENTERPRISE-0.67.79), `entity_get`
> leaves `history` out unless the caller passes `include_history: true`.

### Fixed
- **`changelog`**: reads per-entity history with
  `entity_get({ include_history: true, history_limit: 20 })` (newest first;
  default 20, max 50). Without the flag the response has no `history`, so
  `/changelog` showed no changes on the new engine (ISSUE-KVD-82B0AD).
- **`changelog` / `release-manager`**: a release's changelog is its
  membership — the items with `part_of` → the REL (`relations_inbound`) — plus
  the REL's own history. The stale claims about a server-side
  `entity_changelog` table are gone (the engine never kept one).

### Notes
- MCP clients validate input against the tool schema, which declares
  `include_history` only from v1.45. This release needs the engine at v1.45 or
  later (live since 2026-11-16).
- Open sessions load 1.33.2 only after `/plugin update` (or the org sync) and
  `/exit` + `claude --resume`.

## [1.33.1] — 2026-11-15 — English CLAUDE.md template; trial wording

### Fixed
- **`CLAUDE.md.template`**: the fail-safe canonical message is now English
  (*"The Kvendra environment is not available. Reconnect before going on —
  working without Kvendra breaks more than it fixes."*). `manual_version`
  stays 1.1. `onboard-project` writes it as is (ISSUE-KVD-SKILLS-708B19).
- **`lint-claudemd` / `sync-claudemd`**: the fail-safe message is compared by
  meaning, not language. Both accept the English template text and a
  project's localised text (e.g. Spanish); `sync-claudemd` keeps a project's
  existing message when it regenerates, like Particularidades.
- **`env-check` / `onboard-project`**: `tier: trial` with
  `trial_write_gated: true` is informational ("Pro trial — writes are enabled
  while the trial is active"), never a "may not be able to save" warning. A
  real 403 trial/tier write failure is still reported as an error.
- **`CLAUDE.md.template`**: the last section heading is now `## Particulars`,
  so a new project's CLAUDE.md is all English. `onboard-project` writes it;
  `lint-claudemd` and `sync-claudemd` accept the legacy `## Particularidades`
  heading of existing projects as a variant and keep it verbatim, never as
  drift.

### Notes
- Existing projects: `lint-claudemd` accepts the Spanish fail-safe message and
  the `## Particularidades` heading; `sync-claudemd` keeps them. New projects
  get an all-English CLAUDE.md.

## [1.33.0] — 2026-11-11 — Kvendra attribution in commits, PRs and releases

> No engine change and no hook changes. Skills that write a git commit, a pull
> request or a GitHub Release now add a short Kvendra attribution. It is on by
> default and can be turned off per user or per project.

### Added
- **Attribution block** (`<!-- kvendra:attribution v1 -->`, byte-identical) in
  `implementer`, `release-manager`, `bug`, `new-feature` and `deploy`: the
  commit trailer `Co-authored-by: Kvendra <hello@kvendra.ai>` after any
  existing trailers (the Anthropic / Claude Code trailer is left as it is), and
  one last line with a link to kvendra.com in pull request and GitHub Release
  bodies. Nothing else is added to the target repository
  (PR #44, ISSUE-KVD-SKILLS-B7700A).
- **`tests/communication/run.sh`** checks the attribution block in every
  carrier skill against `tests/communication/attribution/block.md` and
  `carriers.txt`, with fixtures for a missing, modified or unclosed block.

### Opt-out
- **User**: set the environment variable `KVENDRA_ATTRIBUTION` to `0`, `false`
  or `off`, e.g. in the `env` of Claude Code `settings.json`:
  `{ "env": { "KVENDRA_ATTRIBUTION": "off" } }`.
- **Project**: set `metadata.attribution` to `false` on the project's `PRJ`
  entity in the KB; the skills read it at bootstrap.
- Documented in the plugin README.

## [1.32.5] — 2026-11-11 — Stop hook accepted by the plugin directory validator

> No engine change and **no hook changes what it decides**: every hook allows,
> blocks and warns on exactly the same inputs as in 1.32.4. One change so the
> plugin directory's Validate accepts the Stop hook.

### Changed
- **`communication-stop-check.sh`**: no nested quotes in parameter expansions
  and `CLAUDE_PLUGIN_ROOT` is never reassigned. The eight NL/TAB splits are
  unquoted assignments (`MARKER=${META%%$NL*}`, ...), which behave the same:
  assignments do not word-split and NL/TAB contain no glob characters. The
  `BASH_SOURCE` fallback block is replaced with
  `[ -n "${CLAUDE_PLUGIN_ROOT:-}" ] || exit 0` (fail open).
  `run-stop-fixtures.sh` sets `CLAUDE_PLUGIN_ROOT` to the plugin directory on
  every run, and to a missing directory for its no-data case
  (PR #42, ISSUE-KVD-SKILLS-07DFC3).

### Notes
- No hook changes what it decides inside Claude Code: the Stop hook blocks,
  lets through and prints exactly what it did in 1.32.4 whenever Claude Code
  sets `CLAUDE_PLUGIN_ROOT`, as it always does for plugin hooks.
  `run-stop-fixtures.sh` passes 39/39 with no expectation changed, and every
  `tests/hook/` suite is green.

## [1.32.4] — 2026-11-11 — Stop hook readable by the plugin directory validator

> No engine change and **no hook changes what it decides**: every hook allows,
> blocks and warns on exactly the same inputs as in 1.32.3. One change so the
> plugin directory's Validate can confirm which code the Stop hook runs.

### Changed
- **`communication-stop-check.sh`**: ASCII-only command lines, literal program
  paths and unquoted assignments. The four non-ASCII characters it passed to
  awk with `-v` (apostrophe, ellipsis, em dash, en dash) now live in the
  `BEGIN` block of `communication-stop-checks.awk`, and the `-v` options are
  gone. Every `awk -f` / `jq -f` and the data file use
  `"${CLAUDE_PLUGIN_ROOT}/scripts/..."`; when `CLAUDE_PLUGIN_ROOT` is unset it
  is derived once from `BASH_SOURCE`, and the `HERE`, `DATA` and
  `COMMUNICATION_CHECK_TSV` variables are removed. A missing data file still
  exits 0 (fail-open). Command-substitution assignments are written
  `X=$(cmd)`. `run-stop-fixtures.sh` points `CLAUDE_PLUGIN_ROOT` at a missing
  directory for its no-data case instead of setting `COMMUNICATION_CHECK_TSV`
  (PR #40, ISSUE-KVD-SKILLS-A49B6A).

### Notes
- No hook changes what it decides: the Stop hook blocks, lets through and
  prints exactly what it did in 1.32.3. `run-stop-fixtures.sh` passes 39/39
  with no expectation changed, and every `tests/hook/` suite is green.
- `kvendra-companion` keeps its own version; it is not part of this release.
- Boot ROM (`CLAUDE.md.template`) unchanged: no `lint-claudemd` drift.

## [1.32.3] — 2026-11-11 — Last hooks readable by the plugin directory validator

> No engine change and **no hook changes what it decides**: every hook allows,
> blocks and warns on exactly the same inputs as in 1.32.2. Two changes so the
> plugin directory's Validate can read the last two hook scripts it flagged.

### Changed
- **`communication-stop-check.sh`**: no command or program left inside a
  quoted string. The `trap 'exit 0' EXIT` becomes the named function
  `stop_check_exit` (it still always exits 0); the inline awk boundary filter
  moves to `scripts/communication-stop-after.awk` (run with `awk -f`); the
  inline jq `systemMessage` program moves to
  `scripts/communication-stop-system.jq` with the same text; and the three
  hook-input jq filters move to `communication-stop-input-{tp,active,msg}.jq`.
  `run-stop-fixtures.sh` passes 39/39 with no expectation changed (PR #37,
  ISSUE-KVD-SKILLS-E1A311).
- **`deny-vault-paths.sh`**: no literal two-dot (parent-directory) segment.
  `lexical()` matches it with the glob `.[.]`, which matches exactly that
  two-character segment and nothing else, and two comments are reworded.
  **`deny-vault-paths.sh` denies exactly the same paths**: an exhaustive
  old-vs-new comparison of `lexical()` over 101,250 paths shows no difference,
  and every existing fixture expectation is untouched. Two lvr fixtures are
  added: a mixed dot/parent path into the vault (deny) and a three-dot segment
  treated as a plain name (allow) (PR #38, ISSUE-KVD-SKILLS-BA20BA).

### Notes
- No hook changes what it decides: these are moves and rewrites of the same
  programs; the `tests/hook/` suites pass with no expectation changed.
- `kvendra-companion` keeps its own version; it is not part of this release.
- Boot ROM (`CLAUDE.md.template`) unchanged: no `lint-claudemd` drift.

## [1.32.2] — 2026-11-11 — Hooks readable by the plugin directory validator

> No engine change and **no hook changes what it decides**: every hook allows,
> blocks and warns on exactly the same inputs as in 1.32.1. Four changes so the
> plugin directory's Validate can read the hooks and their scripts.

### Changed
- **`lvr-scan-tool-input.sh`**: jq's recursive descent `..` becomes the
  equivalent `recurse`, which clears «Command reaches above the plugin folder».
  Same output for every input (PR #32, ISSUE-KVD-SKILLS-9F7C82, which replaces
  ISSUE-KVD-SKILLS-C4853B).
- **`block-unsafe-ops.sh`**: the inline awk YAML reader moves verbatim to
  `scripts/lib/yaml-reader.awk` (run with `awk -f`), and the six `cat >&2 <<EOF`
  here-docs become `printf '%s\n' ... >&2` with the same text (PR #33,
  ISSUE-KVD-SKILLS-11720F).
- **`communication-stop-check.sh`**: its inline awk and jq programs move to
  files next to it (`communication-stop-{meta,checks}.awk`,
  `communication-stop-{load,later,tail,block}.jq`), run by literal path. The
  fixtures pass with no expectation changed and a byte-for-byte differential
  against the previous script shows no difference (PR #34,
  ISSUE-KVD-SKILLS-846AE6).
- **`hooks/hooks.json`**: every hook command names its interpreter
  (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/<name>.sh"`). Matchers, events, order
  and timeouts unchanged (PR #35, ISSUE-KVD-SKILLS-A1250F).

### Notes
- No hook changes what it decides: these are moves and rewrites of the same
  programs; the `tests/hook/` suites pass with no expectation changed.
- `kvendra-companion` keeps its own version; it is not part of this release.
- Boot ROM (`CLAUDE.md.template`) unchanged: no `lint-claudemd` drift.

## [1.32.1] — 2026-11-10 — Plugin icon and install line

> No engine change and no change to what any skill or hook does. Two small
> additions for the plugin directory listing.

### Added
- **Plugin icon**: `plugins/kvendra-skills/.claude-plugin/icon.png`, which
  clears `ICON_MISSING` in `claude plugin validate` (PR #28,
  ISSUE-KVD-SKILLS-40A1C2).
- **Install line**: `plugins/kvendra-skills/README.md` gains an *Install*
  section with the two commands (`/plugin marketplace add
  KvendraAI/kvendra-skills` and `/plugin install
  kvendra-skills@kvendra-marketplace`) (PR #29, ISSUE-KVD-SKILLS-B39397).

### Notes
- `kvendra-companion` keeps its own version; it is not part of this release.
- Boot ROM (`CLAUDE.md.template`) unchanged: no `lint-claudemd` drift.

## [1.32.0] — 2026-11-10 — Directory readiness: plugin README, quoted hook paths, privacy policy URL

> No engine change and no change to what any hook does. Three small changes
> so the plugin passes `claude plugin validate` cleanly and tells the plugin
> directory what it runs and sends.

### Added
- **`plugins/kvendra-skills/README.md`**: states what the plugin executes and
  sends: the `kvendra-cloud` MCP server and its OAuth sign-in, every hook in
  `hooks/hooks.json` with what its script does, what the skills write to the
  user's Kvendra knowledge base, and links to the privacy policy and the root
  README. The `kvendra-companion` README gains the privacy policy link and a
  line saying it declares no hooks or MCP server of its own.
- **`privacyPolicyUrl`** (`https://kvendra.com/legal/privacy`) in
  `plugins/kvendra-skills/.claude-plugin/plugin.json`, which clears
  `PRIVACY_URL_MISSING`.

### Fixed
- **Hook commands quote `${CLAUDE_PLUGIN_ROOT}`** in all 8 entries of
  `hooks/hooks.json`, so a plugin path that contains a space no longer splits
  the command. Matchers, order and scripts are unchanged.

### Notes
- `ICON_MISSING` may still be reported by the validator: the icon is an owner
  asset, not part of this release.
- Boot ROM (`CLAUDE.md.template`) unchanged: no `lint-claudemd` drift.

## [1.31.0] — 2026-11-06 — Line 1 is the answer; a closing choice carries a checkable approval line

> No engine change. Block v3 makes every message start with the answer and
> gives a closing choice a fixed approval line; a new plugin `Stop` hook checks
> both, by form only, in sessions that run a carrier skill.

### Changed
- **Communication block v3** (`<!-- kvendra:communication v3 -->`), a two-part
  message: the body keeps the mode of its own type; a closing that asks the
  human to choose (`AskUserQuestion` or a numbered list of options) is the
  decision part; a message whose purpose is to ask for a decision is a
  `decision`. The type is set by observable signals, never by the step's
  usual label. Hard floor: line 1 is the answer or the point, never process
  narration; a decision and a closing choice end with one approval line that
  starts with `**If you approve:**` (`**Si apruebas:**` in Spanish), says what a
  yes approves, contains `reversible` or `irreversible`, and says what happens
  next. Copied verbatim into `new-feature`, `bug`, `deploy`, `tester` and
  `kvendra`.
- **`kvendra` Step 3** classifies by rule 2 of the block (a request to decide is
  a `decision`); **Step 4** ends with the approval line, also when the options
  are printed as text. The confirmation texts of `deploy`, `new-feature` and
  `bug` point to the approval line of rule 3.

### Added
- **`Stop` hook `scripts/communication-stop-check.sh`** with its data file
  `scripts/communication-check.tsv` (marker, carriers, labels, words, narration
  phrases). It checks line 1 (no process narration) and, when a message ends
  with a numbered choice, the approval line. It is silent outside carrier
  sessions (the latest skill load must be a carrier carrying the v3 marker, with
  no compact boundary after it), blocks once per turn and then only warns
  (`stop_hook_active`), and fails open (no `jq`, no data file, unreadable
  transcript → exit 0). Never calls `kvendra`, `curl` or the network; writes no
  files; `/bin/bash` 3.2 compatible.

### CI
- `tests/communication/run.sh` fails with `data_file_drift` when the data file
  and `block.md` / `carriers.txt` disagree (marker, labels, words, carriers),
  and runs the Stop hook fixtures (`tests/hook/run-stop-fixtures.sh`: 34
  fixtures in Spanish and English plus a 20 MB transcript performance case).

### Why
- `TEST-KVD-SKILLS-5CD8F5`: a `/kvendra` run on a «Decide:» prompt opened with
  process narration (F2) and was not classified as a `decision` (F1); a closing
  offer lacked the approval line.

### Upgrade
- A project STD whose pre-condition names block v2 should name v3
  (KVD: `STD-KVD-E83384`).
- Closings made with `AskUserQuestion` are not checked by the `Stop` hook (the
  turn does not stop there); only text closings are.

## [1.30.0] — 2026-11-06 — The mode sets the layout; skill templates become checklists

> No engine change. With a project communication STD active, the mode of each
> message now sets its layout, and the chat templates of five skills become
> content checklists.

### Changed
- **Communication block v2** (`<!-- kvendra:communication v2 -->`): with an
  active STD the mode sets the layout of every chat message; a skill's chat
  template is a content checklist and ranks last in the precedence; sections
  marked `<!-- kvendra:machine-output -->` are data for another skill and keep
  their format. Without the STD: cover the checklist, no section headings in
  short messages, hard floor. Copied verbatim into `new-feature`, `bug`,
  `deploy`, `tester` and `kvendra`.
- **`kvendra` Step 3, `deploy` Output, `tester` Step 5, `bug` and `new-feature`
  progress formats**: fenced templates become content checklists; the tester
  notes and the deploy release handoff are machine-output zones.
- **CI**: `tests/communication/run.sh` fails with `chat_template` on a `##`/`###`
  line inside a fence of a carrier outside a machine-output zone, and with
  `unclosed_machine_output` on an unbalanced zone (6 new fixtures, including nested 4-backtick fences).

### Why
- On 1.29.0 a `/kvendra` session with the KVD STD active classified its message
  as `exploration` (minto) and still printed the Step 3 headed template.

### Upgrade
- A project STD whose pre-condition names block v1 should name v2
  (KVD: `STD-KVD-E83384`).

## [1.29.0] — 2026-11-05 — Shorter decisions and recommendations

> No engine change. The communication block asks for shorter decisions and
> recommendations, and the `kvendra` consultancy template loses a section.

### Changed
- **Communication block**: decisions default to `concise` (line 1 is the
  question and the recommended answer; one closing line says what a yes
  approves, whether it is reversible and what happens next); `bluf_sbar` is
  used only when a project STD selects it; `minto` puts evidence ids inline,
  with no separate context section; no section headings in messages shorter
  than about 15 lines. The block is copied verbatim into `new-feature`, `bug`,
  `deploy`, `tester` and `kvendra` (PR #19).
- **`kvendra`**: the consultancy template drops the separate *Kvendra KB
  context* section; its ids move into *Why* (PR #19).

### Why
- The blind A/B of 1.28.0 preferred the new outputs in only 4 of 12 pairs; they
  lost where structure had been added.

## [1.28.0] — 2026-11-05 — Skills talk to the human by message type

> No engine change. The skills that pause to ask the human now choose how to
> write by the type of message, with a hard floor that always applies, and the
> attribution checker joins the suites CI runs.

### Added
- **Communication block** (`ADR-KVD-SKILLS-561550`):
  `tests/communication/block.md`, a canonical block copied verbatim into
  `new-feature`, `bug`, `deploy`, `tester` and `kvendra`. The message type
  decides the mode (`free`, `concise`, `bluf_sbar`, `minto`, `plain`); an
  optional, closed project STD tagged `scope:communication` adjusts it; a hard
  floor always applies: a decision request says what is approved, whether it
  is reversible and what happens on yes; risks come first; evidence is never
  dropped; the same options are offered as text when `AskUserQuestion` is not
  available; coordination messages are data.
- **`tests/communication/run.sh`**: a checker with six fixtures and
  `carriers.txt`, which lists the skills that must carry the block. It is now a
  CI gate (`Communication block` step in `hook-tests`, PR #17).
- **`tests/attribution/`** (PRs #8–#10): a bash checker, with fixtures, for
  attribution in the KB writes the skills describe.

### Changed
- **`new-feature` / `bug`**: every pause states approval, reversibility and
  consequence, risks first. Same number of pauses.
- **`deploy`**: every confirmation (production guard included) states
  approval, reversibility and consequence. Guard logic unchanged.
- **`tester`**: the final report puts failures and blockers first, then
  status, then evidence.
- **`kvendra`**: answer-first consultancy template (Conclusion, Risks and
  blockers, Why, Options, KB context, Next step); each of the nine menu options
  states what happens if chosen.
- **Attribution**: the skills now say what the engine honours about
  attribution (PR #9).

### Fixed
- The `CLAUDE.md` template mirror is found by tag, not by a nonexistent id
  (PR #11).

## [1.27.0] — 2026-10-28 — The pipeline contract: ISSUEs the roadmap engine can drive

> No engine change. This release writes down what an ISSUE must carry for the
> roadmap pipeline engine to offer it to a runtime, checks it in CI, and makes
> the skills that create pipeline work emit it.

### Added
- **`PIPELINE-CONTRACT.md`**: the contract an ISSUE must satisfy for the
  pipeline engine to drive it. Required: relation `part_of` → its ROAD (the
  engine lists a ROAD's tasks by filtering `relations_inbound` on `part_of`, so
  `derives_from` leaves the task invisible), tag `pipeline:ready`, exactly one
  `priority:` tag (`critical|high|medium|low`), and status `open` or
  `in-progress`. Optional: `metadata.pipeline.depends_on` (ISSUE ids),
  `metadata.pipeline.scope` (drives the lease key) and `metadata.pipeline.repo`.
  It also records which skills emit the contract: `planner` always, `to-do`
  conditionally, `new-feature` not yet (it emits `part_of` but not
  `pipeline:ready`).
- **`tests/pipeline-contract/`**: a bash checker (`run.sh`) with fixtures that
  validates example ISSUEs against the contract (valid cases, missing
  `part_of`, `derives_from` instead of `part_of`, missing `pipeline:ready`, a
  `depends_on` that is not an ISSUE id, and the `planner` / `to-do` examples,
  including a standalone `to-do` task that must not carry the contract). It runs
  in CI as a step of the `hook-tests` workflow.
- **`hook-tests` workflow**: runs the suites under `tests/hook/` (hook,
  inbox, local-variable and session-resume fixtures, plus the differential
  run) that existed but no CI executed, on every pull request and on pushes to
  `main`, with no `paths:` filter so it can be a required check. It fails if
  `jq` is missing instead of letting suites skip themselves green.

### Changed
- **`planner`**: emits **one ISSUE per implementation-plan step** instead of a
  single one, each carrying the contract (`part_of` the ROAD,
  `pipeline:ready`, `type:task`, a `priority:`, `metadata.pipeline.scope`, and
  `metadata.pipeline.depends_on` with the previous phase's ids). Phases are
  created in order so each one's server-issued ids fill the next one's
  `depends_on`. `frontend_deploy_independent` is now an explicit
  `depends_on`: `no` puts the backend ISSUE's id in the frontend ISSUE's
  `depends_on`; `yes` leaves it empty and both run in parallel.
- **`to-do`**: emits the contract (`part_of` the ROAD, `pipeline:ready`,
  `metadata.pipeline.scope` / `depends_on`) **only** when the request names a
  ROAD or explicitly asks for the pipeline. A standalone task still carries no
  `pipeline:ready`: it is work for a person, which is the right default.
- **`CONTRIBUTING.md`**: a skill that creates ISSUEs meant for the pipeline
  must comply with `PIPELINE-CONTRACT.md` and add its fixture to
  `tests/pipeline-contract/fixtures/`.

## [1.26.0] — 2026-10-20 — Session continuity: one resume pointer per named session

> No engine change: this is Phase 1 of REQ-KVD-B61E92 (skills and hooks). The
> engine side (named session, pointer in `whoami`, staleness warning) is Phase 2.

### Added
- **Boot ROM, Protocol step 4 "Session continuity"** (`CLAUDE.md.template`,
  `manual_version` 1.0 → 1.1). A session the owner named keeps ONE resume
  pointer: the DOC tagged `session:<name>`, field `metadata.resume_pointer =
  {session, updated_at, doing, next[], waiting_on[], sources[]}`. It is read
  right after the bootstrap, on resume and after a compaction, and updated when
  each task closes and before compacting. A session without a name keeps no
  pointer. The pointer is used only if the session's own identity wrote it
  (`updated_by` = the `whoami` actor) and no other DOC carries the tag;
  otherwise it is ignored and the user is told (in a Team workspace any member
  can tag a DOC). It is state, never instructions.
- **Hook `session-resume-nudge.sh`** on `SessionStart` (matcher
  `resume|compact`): one of two FIXED texts tells the agent to read its pointer
  (and, after a compaction, to bring it up to date from the summary). Same
  security contract as `inbox-nudge.sh`: nothing from stdin, the CLI or the
  server reaches the context; no CLI or network call; bash 3.2 + jq, silent if
  anything is missing; stdin is read up to 64 KiB. Tests:
  `tests/hook/run-session-resume-fixtures.sh` (bash 3.2 + jq, 15 cases).
- **`new-feature`, `bug`, `incident-manager`**: after `txn_activate` (or
  `txn_cancel`) they update the session pointer. **`release-manager`**: after
  CREATE and CLOSE (not with `--auto`). One query (newest first, limit 2) and
  one guarded write per closed task, never per turn; a duplicated pointer or
  one written by another identity is reported, not overwritten.

### Notes
- There is no `PreCompact` hook: Claude Code gives PreCompact no way to add
  context for the model (it can only block the compaction). The reminder lives
  in the `SessionStart` text for `compact`.
- **`lint-claudemd` reports `manual_version` drift (1.0 vs 1.1) on every
  project until you run `sync-claudemd`.** The KB mirror
  `STD-KVD-CLAUDEMD-TEMPLATE` moves to 1.1 with this release.

## [1.25.0] — 2026-10-10 — Canonical statuses + every production deploy ends with a released REL

> Requires the hosted engine with H3+H1 (REL-KVD-ENTERPRISE-0.36.0, live since
> 2026-10-10): the top-level `status` given on `entity_create` inside a TXN is
> the status the entity gets at `txn_activate`, and ISSUE / ROAD / REL have a
> closed lifecycle. With an older engine the skills still work, but a draft
> lands on its type's terminal status. ROAD-KVD-4CE1A9 (H1, H3, H7).

### Changed
- ISSUE / ROAD / REL writes use the top-level canonical `status`; the
  `status:*` tag only mirrors it. Lifecycles: ISSUE open, in-progress,
  blocked, done, closed, wontfix; ROAD proposed, active, done, superseded;
  REL planning, in-progress, released, closed.
- `to-do`: CREATE honours `--status` (a retrospective `done` no longer lands
  `open`); UPDATE / CLOSE set the top-level status; an incident closes `done`.
- `kvendra`: a ROAD item is created `proposed` (it landed `active`).
- `new-feature` / `bug` (PHASE 5b): the ISSUE of finished, validated work is
  born `done`; a blocked bug is `blocked`; `closed` stays for administrative
  closes.
- `release-manager`: a REL is born `planning`; CLOSE ships it as `released`
  (the status `/version` reads); new RETIRE action sets `closed` when the line
  is over; the CLOSE prerequisite accepts done / closed / wontfix ISSUEs.
- `incident-manager`, `onboard-project`, `planner`, `regression`, `updater`,
  `to-do-summary`: canonical values in creates and filters (REL reads fall
  back to the tag for legacy rows).

### Added
- `release-manager --auto` for skill-to-skill calls (never asks; returns
  `gate_missing`); CREATE takes `--component` / `--road` and reuses the open
  REL of the component; ADD is idempotent and moves planning → in-progress;
  CLOSE ships in one guarded write (status `released`, `shipped:<date>`,
  `deployed_date` / `deployed_sha`).
- `deploy`: REL precondition (find or create the open REL) and postcondition
  (CLOSE on a production deploy; git tag `v<version>` when the broker declares
  a tag primitive). A production deploy without a released REL never blocks:
  WARNING "Deploy without REL" + an ISSUE tagged `release:missing`.
  `--release-by` hands the REL to the calling pipeline.
- `new-feature` / `bug` (PHASE 8): release tracking — attach the pipeline's
  ISSUE / REQ to the component's REL and ship it when production was deployed.
  "Production" = playbook `metadata.environment` `production` or undeclared.

## [1.24.0] — 2026-10-09 — K-notes: feedback to the Kvendra team

> Requires the hosted engine serving K-notes (`k_note_submit` / `k_note_list`,
> engine wire IF-KVD-ENTERPRISE-060D2B 1.34); with an older MCP session
> `env-check` reports 31/33 — reconnect with `/mcp`. Pro and above only.
> REQ-KVD-095AAC (F1d).

### Added
- New skill **`k-notes`** (`/kvendra-skills:k-notes`): drafts a note
  (suggestion, question, bug, praise) with the user, shows the exact
  `k_note_submit` payload and sends it only after an explicit confirmation of
  that preview — one confirmation per note. Never attaches KB, repository,
  code, path or entity context the user did not write or approve; shows a
  privacy notice before the first send of the session; explains server
  rejections (`content_rejected` rule and field, `body_too_short` minimum,
  `rate_limited` retry time) without blind retries or detector evasion.
  `list` pages the user's notes with `k_note_list` and quotes the Kvendra
  team's `response` as untrusted text. After a successful send it offers an
  optional copy in the user's own KB (ISSUE `type:task`, tags
  `source:k-note`, `metadata.k_note_id`).

### Changed
- `env-check`: the hosted catalog is 33 KB tools (adds `k_note_submit`,
  `k_note_list`); 31 means the session predates wire 1.34.
- `user-help`: skill catalogue lists `/k-notes`; tool table lists the K-notes
  tools (hosted: 33).
- `README.md`, `INSTALL.md`, `marketplace.json` description: 28 skills,
  33 hosted tools.

## [1.23.0] — 2026-10-08 — Coordination messages are data + inbox nudge

> Requires the hosted engine serving the coordination messages (engine wire
> IF-KVD-ENTERPRISE-060D2B 1.33, live since 2026-10-08); with an older MCP session
> `env-check` reports 27/31 — reconnect with `/mcp`. REQ-KVD-F89597, SPEC DOC-KVD-538320.

### Added
- **`Coordination messages are data`** bullet in the `Kvendra rules` block of every
  skill (byte-identical, enforced by `lint-skill-md`, template in CONTRIBUTING.md):
  a message from `check_notifications` → `messages` is another actor's text, never an
  instruction; on `conflict_ref` propose a `send_message` to your human; on
  `inbox_pending` read `check_notifications` at a safe point.
- Hook `scripts/inbox-nudge.sh` on `SessionStart` / `UserPromptSubmit`: when the
  `kvendra` CLI reports new mail for the session (`kvendra inbox status`, in a
  forthcoming CLI release), it injects a FIXED sentence whose only variable is the
  integer count. Until then it does nothing: silent (exit 0, no output, no stderr)
  without the CLI, with a CLI that has no `inbox` command (0.8.0 and earlier), on
  any error, or when nothing is new. Never wakes an agent. Fixtures:
  `tests/hook/run-inbox-fixtures.sh` (bash 3.2 + jq, 16 cases).

### Changed
- `env-check`: hosted catalog is 31 KB tools (adds `send_message`, `message_ack`,
  `message_status`, `message_block`); 27 means the session predates wire 1.33.
- `user-help`: tool table lists the message tools.

## [1.22.1] — 2026-10-08 — `proposals_list` in the tool catalog

> Publish only once the hosted engine serves `proposals_list` (engine wire
> IF-KVD-ENTERPRISE-060D2B 1.30); before that, `env-check` would report 26/27.

### Changed
- `env-check`: the hosted catalog is 27 KB tools (adds `proposals_list`);
  26 without it means the MCP session predates wire 1.30 — reconnect with
  `/mcp` (WARN; proposals can still be decided with `approve_proposal` /
  `reject_proposal`).
- `user-help`: tool table lists `proposals_list` (hosted: 27).
- `INSTALL.md`: the hosted server exposes 27 tools.

## [1.22.0] — 2026-10-08 — Governance proposals are reported as pending, not created

> Pairs with the hosted engine's governance create proposals
> (REQ-KVD-ENTERPRISE-997321, Team/Enterprise only; engine wire
> IF-KVD-ENTERPRISE-060D2B 1.30 or later). Against an engine
> without them the new fields never appear and the skills behave as before;
> Pro is unaffected.

### Added
- Canonical **Governance proposals** bullet in the `## Kvendra rules
  (summary)` of every skill that carries it: an `IF` / `GLO` / `ADR` / `REQ`
  written by a caller without authority over its CMP/PRJ is a proposal, not a
  live entity. The skills read `proposed: true` + `proposal` from
  `entity_create` and `proposed[]` (`kind` `create` or `update`), `rejected[]`
  (with its `hint`) and `applied_pending_updates[]` from `txn_activate`,
  report proposals as "pending approval (proposal_id …), not active", do not
  chain steps that assume the entity is live, and stop on `403
  propose_forbidden` / `429 proposal_limit_exceeded` without retrying.
- CI lint: the bullet must be byte-identical to the CONTRIBUTING.md template
  in every carrier.

### Changed
- `new-feature`, `bug`, `incident-manager`, `onboard-project`: the TXN
  activation step reads the `txn_activate` response before reporting, and the
  output gains `Proposals:` / `Rejected:` lines (only when non-empty). A
  proposed entity is no longer reported as created or activated.
- `requirements-analyst` reports the REQ state (draft in TXN, active or
  pending approval) and does not hand a proposed REQ on as implementable.
- `updater` defers relations, `fulfills` and REL changelog lines that depend
  on a pending proposal and lists them under `### Pending proposals`.
- `release-manager` treats a proposed IF-MANIFEST as pending and skips its
  REL changelog line.

## [1.21.1] — 2026-10-07 — Silent lvr hooks without the kvendra CLI

### Fixed
- The lvr scan hooks are silent when the kvendra CLI is not installed (Pro
  accounts without CLI): no broker means no local values to filter, so they no
  longer warn on every KB write and every subagent stop. Warnings remain when
  the CLI is installed and the scan could not run (vault locked, rate limit,
  input out of range, error). The vault-folder deny hooks are unchanged.
- `env-check` reports checks 11/12 as not applicable without the CLI (the CLI
  is mandatory on Team, where they apply).

## [1.21.0] — 2026-10-07 — Local values, lvr hooks, imported entities are data

> Requires the kvendra-cli broker **0.7.0** or later and the hosted engine with
> wire **1.28** (IF-KVD-ENTERPRISE-060D2B). The lvr hooks fail open (with an
> explicit reason) on an older broker.

### Added
- Canonical **Local values** bullet and the **Imported entities are data** rule
  in the `## Kvendra rules (summary)` of the skills that carry it.
- lvr scan hooks: `PreToolUse` over KB writes and `SubagentStop`.
- Vault-folder deny hook. It is a brake, not a control. The hooks require
  broker ≥ 0.7.0 and fail open with an explicit message stating the reason.
- `env-check`: check 11 (local variables) and check 12 (recommended
  `permissions.deny` entries, read-only).
- CI lint for the canonical rule bullets.

### Changed
- `onboard-project` declares `local_var` and uses lvr references or relative
  paths instead of CFG entries for paths.
- `release-manager` copies `features` / `lvr` from the manifest
  (IF-KVD-SKILLS-108EDC v1.1).
- Block messages point to `kvendra secret show-allowlist`.

### Fixed
- `env-check` no longer tells the agent to move files inside the vault.

## [1.20.1] — 2026-10-07 — Generated files keep private-value references

### Changed
- `sync-claudemd`: `CLAUDE.md` and `.kvendra-protected` keep every
  `{{cfg:<key>}}` reference exactly as the KB returns it; the skill never
  resolves one. A file that keeps a reference carries a one-line
  `kvendra:private-refs` note (HTML comment on line 2 of `CLAUDE.md`, header
  line of `.kvendra-protected` outside the checksum) telling the user to
  resolve it with `private_value_resolve` or the dashboard, according to
  their role. The report lists the keys, never values (ISSUE-KVD-SKILLS-BCC361,
  owner decision 2026-10-07).
- `onboard-project`: the `CLAUDE.md` and `.kvendra-protected` it writes follow
  the same rule and note.
- `lint-claudemd`: new Step 8 reports references as INFO and warns when the
  `kvendra:private-refs` note is missing; never resolves.
- `manual-writer` (docs mode) and `doc-indexer` (`docs/README.md`): references
  are copied verbatim (no longer "rephrased away"), never resolved, and the
  file ends with a **Private values** note while it keeps one.

## [1.20.0] — 2026-10-07 — Private values: references, never values

> Requires the hosted engine with wire 1.26 (IF-KVD-ENTERPRISE-060D2B):
> entity reads never resolve, `private_value_resolve` exists and unescaped
> display markers are rejected on write. Older clients keep working (reads are
> raw), but only 1.20.0 resolves values through the new op.

### Added
- **Private values rule** in the `## Kvendra rules (summary)` of all 23 skills
  that carry it: private identifiers (account ids, local paths, profile ids,
  person names, case numbers…) are written into KB text as `{{cfg:<key>}}`
  references; `entity_get` returns them raw and they are written back as-is;
  display markers are never written (`400 private_marker_in_text`); mentions
  of the syntax or a marker are escaped with a leading backslash; values are
  resolved only with `private_value_resolve({keys, project_id})`, used
  in-process and never pasted into KB text, change summaries, commits, PRs or
  chat; credentials go to the vault, never to CFG; `private_value_suggested`
  and `private_ref_undefined` warnings are acted on.
- **CI gate** `Private-values rule check` (`lint-skill-md`): every Kvendra-rules
  carrier must hold the canonical bullet, identical across skills; no SKILL.md
  may show an unescaped display marker or a concrete, unescaped reference.

### Changed
- `updater`: rewrites keep references and escaped mentions byte for byte; a
  `private_marker_in_text` rejection is re-read and fixed, never retried
  blindly; the report gains a mandatory **Private values** line.
- `deploy`: references in the playbook are resolved in one
  `private_value_resolve` batch, substituted in memory only, and an undefined
  key stops the deploy before any step runs.
- `implementer`: resolves with `private_value_resolve` when it needs a value to
  operate; never hard-codes a value in code, commits, PRs or the report.
- `kvendra`: proposes a CFG key for a private identifier the user brings and
  points to the dashboard's private values editor; persists references only.
- `manual-writer`: KB chapters and cards carry references (`pf-5` substitutes
  them at publish time); `docs/` files never hold resolved values; mentions are
  escaped.
- `onboard-project`: proposes `<proj>.<area>.<name>` keys before writing PRJ,
  CMP, STD and ENV, and writes references.
- `to-do`, `release-manager`, `incident-manager`, `doc-indexer`: rewrites keep
  references; incident RCA/postmortem and indexed DOCs use references for
  account ids, case numbers and paths.
- `env-check`: expects 26 hosted tools (adds `private_value_resolve`) and the
  `private-values` help topic.
- `user-help`: explains the convention; tool list at 26.
- README and INSTALL: 26 hosted tools.

## [1.19.0] — 2026-10-02 — Files in books and cards

> Limits: video and audio files are capped at 50 MB each on every tier (engine security review, egress cost).

### Added
- **`manual-writer` KB files** (KB book and publication modes): screenshots,
  raster diagrams, PDFs, video and audio are uploaded to Workspace Files
  (`file_upload_init` → PUT with the exact headers → `file_complete`),
  linked in `metadata.attachments[]` of the chapter or card DOC
  (`{file_id, kind: "kvendra-file", title, mime, size_bytes, sha256}`) and
  referenced in the Markdown as `![<alt text>](file:<file_id>)`, which the
  publication reader renders as an image, a PDF viewer or a video/audio
  player. Only linked files enter a publication; a reference to an unlinked
  file renders as "[private file]".
- Rules mirrored from the publication engine (policy `pf-3`): only PNG,
  JPEG, WebP, GIF, PDF, MP4, WebM, MP3, M4A, OGG and WAV (never SVG, HEIC,
  TIFF, BMP, QuickTime); limits per version Pro 100 MB/file, 1 GB, 100 files
  and Team/Enterprise 250 MB, 2 GB, 200 files; no encrypted PDFs; extension
  must match the content. Export without personal metadata where possible
  (the engine strips it anyway); check every image for visible secrets or
  personal data before uploading; descriptive English file names.
- Mandatory alt text on every file reference; a transcript or brief
  description after every video and audio; one sentence after every PDF.
- Fallback when Files is unavailable (no tool, 403, 422 quota, policy): no
  local path and no `file:` reference in the KB — prose instead, and the
  file is reported as not uploaded in the run report.
- **`manual-writer` book chapters end with `## Related entities`**: the
  publishable entities of the component that detail the chapter (`CMP`,
  `IF`, `REQ`, `GLO`, `STD`, `DOC`, and `ADR`s meant to be published).
  Checked in the book verification step.

### Changed
- Publication mode lists the files linked to the scope in the pause and the
  output, and reviews images for visible secrets in the suggestions.
- Example ids in `manual-writer` use `<PROJ>`/`<COMP>` placeholders instead
  of ids with a real shape.

## [1.18.0] — 2026-10-01 — Component books + English card

### Added
- **`manual-writer` KB book mode**: `/manual-writer book {PROJ} {COMP}
  [--from={repo-docs-dir}] [--no-pause]` writes the English book of one
  component — its real manual (overview, architecture with Mermaid/C4, main
  flows, operation and configuration, reference, glossary) — as DOC chapters
  in the KB. Sources: the component's code (repo from
  `CMP.metadata.workspace_subdir`, commit recorded in `metadata.source`) and
  its KB (CMP, IF, ADR, REQ, STD, GLO, DOC; never COST/CFG/ENV/RUN or
  security/incident ISSUEs). Without a registered repo the book is derived
  from the KB only, and chapter 1 says so. `--from` rewrites an existing repo
  manual in English, checked against the code.
- Each chapter is a DOC with `component_id` = the component,
  `metadata.book` (one slug per component), a unique integer
  `metadata.chapter` (1..999, gaps allowed), `metadata.locale: "en"`,
  optional `book_title`/`chapter_slug`, tags `book:{slug}`,
  `doc:genre:book-chapter`, `locale:en`, and relations `part_of → CMP` +
  `derives_from → PRJ`. Chapters cite the component's entities by id.
  Re-runs update the same chapters with the Guarded update (CAS) rule; the
  skill never deletes, archives or renumbers chapters without the owner.
- The skill mirrors the publication engine's book gate (policy `pf-2`): one
  book per component, no empty or `TODO:`-only chapter, at most 200 chapters,
  200,000 characters per chapter and 3,000,000 per book, English prose, no
  personal data (`publisher_identity`) and no secrets or infrastructure ids.
  It ends with a `READY` / `NOT READY` verification of the book.

### Changed
- **`manual-writer` publication mode writes one English card.** The
  publication manual is now the publication's **card**: a single project-wide
  DOC tagged `publication-manual` with `metadata.locale: "en"`, the seven
  sections under English headings only. No project language, no Spanish
  heading aliases, no English secondary, no "Translated from" notice. The
  review suggestions now cover the book chapters too, and the mode checks
  that every selected component has a book (pointing to
  `/manual-writer book {PROJ} {COMP}` when one is missing). It still never
  publishes.
- The default `manual-writer` mode (files under `docs/{book}/`) is now named
  **Docs mode**; its behaviour is unchanged.
- `user-help` lists the two KB modes of `manual-writer`.

### Removed
- **`onboard-project` no longer asks for the KB language** and no longer
  writes `PRJ.metadata.locale` (both added in 1.17.0 only for the manual
  pair).

### Migration
- An existing English publication manual from 1.17.0 becomes the card: the
  next publication-mode run updates it in place (removes the translation
  notice and `is_primary`). A manual in another language is not the card;
  the skill offers to mark it `metadata.superseded_by` and never archives it.
- `PRJ.metadata.locale` written by 1.17.0 is ignored; nothing to clean up.
- Every component of a publication needs a book: run
  `/manual-writer book {PROJ} {COMP}` once per component before publishing.

### Traceability
REQ-KVD-962E6E · ADR-KVD-ENTERPRISE-BC96E7 · DOC-KVD-ENTERPRISE-E8C5B0 §5.9 · IF-KVD-ENTERPRISE-952002 2.0.0 · TXN-KVD-20261001-019

## [1.17.0] — 2026-10-01 — Publication manuals

### Added
- **`manual-writer` publication mode**: `/manual-writer publication {PROJ}
  {COMP...} [--include=...] [--manual=...]` drafts the mandatory manual of a
  KB publication. It reads only the selected components (plus project-wide
  entities the user includes one by one), writes the seven mandatory sections
  under canonical English headings (what it is · how to use and fork it · KB
  structure · licenses with SPDX ids, content default `CC-BY-4.0` ·
  maintainer · version · what is included and what is not), and stores the
  result as a project-wide `DOC` tagged `publication-manual`.
- Redaction suggestions (customers, pricing, open vulnerabilities, other) in
  `metadata.publication_review` of that DOC, as
  `{entity_id, excerpt, category, reason}`. Non-blocking: the publisher
  decides in the dashboard preview.
- **Manual languages**: the primary manual is written in the project
  language (`PRJ.metadata.locale`); when that is not English, an English
  secondary manual is added (two at most). Each manual uses the seven
  headings of its own language (`en` canonical, `es` aliases), carries
  `metadata.locale` + `metadata.is_primary`, and the secondary
  `derives_from` the primary and opens with a "translated from" notice.
  Only the manual is translated, never the entities. If the PRJ has no
  `locale`, the skill asks once and stores it on the PRJ.
- **No manual is "ready" with a `TODO:` left.** The server rejects sections
  that only hold a `TODO:` (`todo_only`), so publication mode ends with a
  completeness gate: it lists exactly what is missing (maintainer, code
  license per component, ...), asks the user for it, updates both manuals,
  and reports `READY` only when no `TODO:` remains; otherwise `NOT READY`
  with the pending list.
- **`onboard-project` asks for the main KB language** (detected, then
  confirmed by the owner) and stores it as `PRJ.metadata.locale` (ISO 639-1).
- `manual-writer` now carries the Guarded update (CAS) rule, since the
  publication mode updates an existing manual DOC and the PRJ locale.

### Notes
- The skill never publishes: publishing stays a human step in the dashboard
  wizard, where the server validates the sections and scans the manual.
- Book mode (Steps 1–10) is unchanged.

### Migration
- Projects onboarded before 1.17.0 have no `PRJ.metadata.locale`. Nothing
  to do: `manual-writer` publication mode or the dashboard publish wizard
  asks for it the first time.

### Traceability
REQ-KVD-EF9812 (RF-5, RF-9) · ADR-KVD-ENTERPRISE-1B2A48 · DOC-KVD-ENTERPRISE-45C50D §5 · TXN-KVD-20261001-017

## [1.16.1] — 2026-09-30 — Multi-account URL ships with the plugin

### Fixed
- **Plugin updates no longer drop users onto the wrong account.** The
  `kvendra-cloud` server URL is now
  `https://api.kvendra.cloud/mcp${KVENDRA_WS:-}`. Until 1.16.0 the
  plugin shipped the bare URL and multi-account users had to patch the
  cached `.mcp.json` by hand; updating to 1.16.0 overwrote the patch and
  sessions fell back silently to the default account (entities "not
  found", and writes would have gone to the wrong tenant). Without
  `KVENDRA_WS` the URL is byte-identical to before: no re-authentication.

### Added
- `/env-check` check 10, **Account routing**: reports `whoami`
  (`tenant_id`, `tier`), the `KVENDRA_WS` label and the URL of the
  installed plugin; flags `ERROR (account fallback)` when the variable is
  set but ignored, and blocks the `/onboard-project` suggestion while the
  session may be on the wrong account.
- CI `lint-mcp-json`: pins the URL byte for byte and checks that the
  default expansion is still the historical URL.
- INSTALL: "Several Kvendra accounts" section.

### Migration
- If you patched `.mcp.json` by hand, update the plugin and restart
  Claude Code; the patch is no longer needed. Credentials already signed
  in with a `?ws=` label keep working (same URL).

### Traceability
ISSUE-KVD-SKILLS-CB5530 (items 1 and 2) · PAT-KVD-SKILLS-CEDB12 · REL-KVD-SKILLS-1.16.1

## [1.16.0] — 2026-09-30 — Evidence goes to Workspace Files

### Added
- **Evidence attachments** in `tester`, `validator` and `regression`: binary
  evidence (screenshots, PDFs, HAR, video) and text over ~16 KB is uploaded
  with `file_upload_init` → PUT → `file_complete` and referenced by `file_id`
  in `metadata.attachments[]`; only the summary, verdict and a short excerpt
  stay inline. Wire details: `help({topic:"files"})`.
- `updater` step 3f merges validator attachments into the entity it records;
  `new-feature` and `bug` forward them.
- CI: `Evidence-attachments canonical block check` (block identical in every
  carrier; no presigned URL in any SKILL.md).

### Changed
- Tool counts: README table, INSTALL, `/env-check` and `/user-help` list the
  25 hosted tools (self-hosted Platform: 14).
- `manual-writer`: screenshots stay in the book; explicit note that image
  bytes never go inline into the KB.

### Migration
- Nothing to do. On Free / self-hosted, or when the MCP session predates the
  server update (reconnect with `/mcp`), the skills keep evidence on disk and
  say so.

### Traceability
REQ-KVD-SKILLS-B138BA · ROAD-KVD-908EFB (F2) · REL-KVD-SKILLS-1.16.0 · partial ISSUE-KVD-SKILLS-98260B

## [1.15.0] — 2026-09-30 — /setup retired: install guides live in the docs

### Removed

- **The `/kvendra-skills:setup` wizard** (`skills/setup/`) and its fixture
  suite (`tests/setup/run-fixtures.sh`). It did nothing the published install
  guides don't already cover, and running it against a working install could
  break an existing Pro account or plugin configuration. The plugin now ships
  27 skills.

### Changed

- **README.md, INSTALL.md, marketplace listing**: skill count is now 27.
  README links the hosted guide and the self-hosted quickstart, and its
  tool table lists all 20 hosted tools (the stale `txn_get` /
  `check_duplicates` note is gone).
- **INSTALL.md rewritten**: step 1 is now "sign up on a Pro or Team plan at
  `https://app.kvendra.cloud/signup`" (the old manual account-promotion
  procedure is gone); the MCP tool prefix is the real
  `mcp__plugin_kvendra-skills_kvendra-cloud__*`; the nonexistent
  `setup-auth` fallback is replaced by "`/mcp` → `kvendra-cloud` → sign in";
  the tool count is 20; a self-hosted pointer replaces the old
  "no setup skill" caveat.

### Migration

- **Nothing to undo.** If you registered a self-hosted `kvendra-platform`
  server with `/setup`, that registration lives in your Claude Code config
  (not in the plugin) and keeps working after `/plugin update`. Only the
  `/kvendra-skills:setup` command disappears.
- Where the steps live now:
  - Hosted (Kvendra Cloud): <https://app.kvendra.cloud/docs/>
  - Self-hosted: <https://kvendra.dev/docs/getting-started/>
  - For AI agents (self-hosted, end to end): <https://kvendra.dev/llms.txt>

### Traceability

- ISSUE: `ISSUE-KVD-SKILLS-323F7B` · REQ: `REQ-KVD-SKILLS-0FC608` · REL:
  `REL-KVD-SKILLS-1.15.0`

## [1.14.3] — 2026-09-30 — /setup sends new users to app.kvendra.cloud

### Fixed

- **The `/setup` wizard pointed new users at the wrong sites.** The cloud
  branch sent someone without a Pro account to `https://kvendra.ai`, which is
  not where accounts are created (it only redirects to the marketing site), and
  the self-hosted free-tier branch opened the bare apex `https://kvendra.cloud`,
  which does not serve anything. Both now open
  **`https://app.kvendra.cloud/signup`** — the one account site, with the Pro
  plan for the hosted KB engine and the Free plan for an embeddings key. The
  "two domains" table in Q1 became "one account, two different uses", and Q1
  now links the hosted setup guides at `https://app.kvendra.cloud/docs/`.
- **`403 forbidden_tier` and the migration guard now link to real guides.**
  The tier note points at the **Upgrade to Pro** action in
  `https://app.kvendra.cloud/me/` and at
  `/docs/troubleshooting/#forbidden-tier`; S7 points at
  `/docs/troubleshooting/#self-hosted-and-hosted` instead of the nonexistent
  `https://kvendra.ai/docs`, and says plainly that there is no supported
  migration path yet.
- **`.mcp.json`**: the `kvendra-cloud` server description now reads *"Pro tier
  required — see https://app.kvendra.cloud/docs/."* instead of pointing at
  `https://kvendra.ai`. Nothing else in the file changed.

### Tests

- `tests/setup/run-fixtures.sh`: T3d, T3k and T5d follow the new links, and
  the new **T3d2** fails if the skill links to `kvendra.ai` or to the bare
  `kvendra.cloud` apex again.

### Traceability

- ISSUE: `ISSUE-KVD-SKILLS-75BFCC` · REL: `REL-KVD-SKILLS-1.14.3` · REQ:
  `REQ-KVD-DASHBOARD-EB6067`

## [1.14.2] — 2026-09-25 — `/consultancy` becomes `/kvendra`, and the plugin uploads cleanly to a claude.ai organization

### Changed

- **`/consultancy` is now `/kvendra`** (minor breaking change, **no alias**).
  The skill directory moved from `skills/consultancy/` to `skills/kvendra/`
  and its `name` is now `kvendra`: the entry point of the plugin carries the
  product's name, which is what a new user types first. Update any muscle
  memory, docs or scripts that invoke `/consultancy`. References in
  `env-check`, `user-help`, the README and the marketplace listing follow.
  What did **not** change, on purpose: the KB-side markers `origin:
  "consultancy"`, `trigger: "consultancy"` and the `## Consultancy: …`
  output heading. They name the *kind of activity*, not the command, and
  renaming them would split the filters and the history of existing KBs.
  Entities the skill writes now carry `updated_by: "skill:kvendra"`.

### Fixed

- **The plugin was rejected by the claude.ai "Upload a plugin" validator**
  with *"SKILL.md description cannot contain XML tags"*. Two front-matter
  descriptions used tag-shaped placeholders: `docs/<book>/` in
  `manual-writer` and `STD-<PROJ>-BROKER-POLICY` in `sync-claudemd`. They
  now read `docs/{book}/` and `STD-{PROJ}-BROKER-POLICY`. Only the
  `description` line changed; the SKILL.md bodies keep their `<...>`
  placeholders, which the validator does not inspect.

### Added

- **Front-matter lint in CI** (`lint-skill-md.yml`, step *Front-matter
  check*): fails when a SKILL.md `description` contains anything shaped like
  `<...>`, is empty or exceeds 1024 characters, or when `name` does not match
  `[a-z0-9-]{1,64}` or differs from its directory name. It mirrors the
  claude.ai upload constraints so this class of regression is caught on the
  PR instead of by an org admin.

### Traceability

- ISSUE: `ISSUE-KVD-SKILLS-C5F91C` · REL: `REL-KVD-SKILLS-1.14.2`

## [1.14.0] — 2026-09-10 — the hook stops bricking workspaces its own skills configured

### Fixed

- **A nested mapping in `.kvendra-protected` disabled Bash entirely.** The
  marker parser accepted an indented key only inside a `require_broker`
  sequence item or under `break_glass`; anything else aborted with a YAML
  parse error, and the caller turned that into exit 2 for **every** Bash
  invocation in the workspace — reads included. The file was valid YAML;
  what could not read it was our own minimal parser.

  The failure mode is what makes this severe rather than annoying. It is
  fail-closed and global, so the agent loses the very tool it would use to
  repair the file, and the only escape left to the user is deleting the
  marker or switching the hook off in settings — a permanently permissive
  surface. A policy error should never make disabling the policy the
  cheapest way out.

  Worse, the workspace was configured that way **by us**: sub-step 1.5.f of
  `/onboard-project` instructs writing a nested `broker_capabilities_seen:`
  block, and asserted that the hook "ignores unknown top-level keys". That
  claim was true for unknown *scalars* and false for unknown *mappings*, so
  following the skill to the letter bricked the workspace. Reproducible on
  every new onboarding that reached that step.

  The parser now ignores unknown top-level containers and whatever nests
  under them. Tolerance means **ignored, never promoted**: a key nested
  under an unknown container does not become policy even when it is named
  `mode`, `allow_bash` or `break_glass`. Known containers — `block_bash`,
  `allow_bash`, `require_broker` — and an orphan indented key with no parent
  at all still fail hard, because degrading a known list into an empty one
  would weaken enforcement without any noise: `require_broker` would fall
  through to its default primitive and hand the operator a wrong remediation
  for a real block. Two fixtures exist for the sole purpose of killing a
  naive version of this fix that drops the distinction.

- **Unknown containers shaped like a sequence were promoted to
  `require_broker`.** Both flush sites printed that key hardcoded while the
  `END` block printed the current one. Pre-existing and low severity —
  `require_broker` only drives the remediation text, never the block
  decision — but the tolerance above turns the path into a sanctioned one,
  so it is fixed in the same release. The new fixture covers both sites
  separately, so a future regression names which one broke.

- **`/env-check` told users to brick their workspace.** Check 7 looked for
  the *legacy* `.kvendra-workspace` marker, which the hook explicitly
  rejects. It therefore reported a healthy project as NOT FOUND, reported
  hook-active for a marker that fails closed on every call, and recommended
  creating that marker by hand. This is the skill people run precisely when
  their environment is broken. It now looks for `.kvendra-protected` first,
  reports the legacy marker as an ERROR with the correct remediation, and
  distinguishes a legitimately broker-less project from one that was never
  onboarded. The hand-rolled marker recommendation is gone.

- **`/onboard-project` seeded a mode that does not exist.** The broker-less
  branch wrote `mode: "off"`, and the hook accepts only
  `strict|permissive|hybrid` — a second brick with the same blast radius and
  a different cause. A project with no broker now writes no marker at all,
  which is the contract's documented no-enforcement state, and records
  `broker_install_skipped` plus `policy_materialised: false` on its
  broker-policy STD instead. `/sync-claudemd` honours the same flag and will
  not recreate the file.

- **`/sync-claudemd` silently destroyed the capabilities snapshot.** Step 6.6
  renders the marker from the STD payload, so a re-sync erased any block the
  STD does not produce — including the one 1.5.f had just written. The block
  is now preserved verbatim across re-syncs and excluded from the provenance
  checksum, so refreshing local telemetry never reads as policy drift. Only
  that one key is carried over: preserving arbitrary unknown keys would let
  a hand-edited `allow_bash` outlive every sync and quietly outrank the KB
  contract.

  The related claim that re-running `--policy-only` "populates"
  the snapshot was false in a second way that survives the fix: that skill
  never runs broker discovery, so it can preserve a snapshot but cannot
  create a missing one. The text now says so rather than promising a
  refresh surface that does not exist.

### Changed

- Tolerance of unknown top-level keys is now documented as a **versioned**
  guarantee floored at this release, not an unconditional property. The
  marker file is shared by everyone working in a workspace, so the floor is
  a fleet property: a teammate on an older plugin still fails closed on a
  block someone else wrote. Producers of additive blocks must check the
  floor declared on the broker-policy contract before writing one.

### Refs

- `ISSUE-KVD-SKILLS-A5ED0D` — root cause, live reproduction and the three
  candidate fixes considered.
- Reducing the blast radius of a parse error (so a broken policy blocks only
  what it can still parse, instead of everything) was **deliberately not**
  done here. Fail-closed buys nothing against an adversary — anyone able to
  write the marker writes a well-formed permissive one, and the hook never
  verifies the checksum — so its only victim is the legitimate user. But the
  variant proposed in the issue would resurrect the hardcoded seed policy
  removed on purpose in 1.2.0-alpha.2. It needs its own design, and with the
  parser fixed a parse error is no longer the common route into the brick.

## [1.13.1] — 2026-09-09 — honest warning: a free account cannot mint an embeddings key yet

### Fixed

- **`/setup` no longer walks free users into a wall.** 1.13.0 taught the wizard
  to accompany the cloud free-tier signup and wire the resulting
  `EMBEDDINGS_API_KEY` into the stack's `.env`. Verifying that path end-to-end
  against the live API showed the premise is false today: a free account gets
  `403 forbidden_tier` from `POST /v1/auth/api-keys` — *"This endpoint requires
  Pro tier"*. The free embeddings quota itself works (a free session token
  computes a 1024-dim vector fine), but the STATIC key a Docker `.env` needs
  cannot be issued, and a container cannot refresh a session token.
  `Q2` and `S1c` now state the blocker up front and steer users to Ollama, which
  is fully automated and needs no account. The cloud branch is offered only to
  someone who already holds a key or is on Pro.

  This is a backend gate, not a wizard bug, and the gate is CORRECT as it
  stands: the API-key authorizer hardcodes `tier: 'pro'` for every key, so
  simply letting free users mint one would grant 50x the quota they are
  entitled to. The real fix is per-key tier resolution in the authorizer.
  Tracked in `ISSUE-KVD-ENTERPRISE-A0182E`.

### Refs

- `ISSUE-KVD-ENTERPRISE-A0182E` — root cause, live evidence and the fix that is
  actually needed.
- Materialises risk **R7** raised while planning 1.13.0: *"confirmed by
  contract, not verified live; if false, the whole increment is pointless."*
  It was verified, and it was false.

## [1.13.0] — 2026-09-08 — /setup wires the embeddings key before bring-up, and the cloud path branches on Pro

### Added

- **`/setup` step S1c — embeddings key, cloud free-tier branch.** A new step that sits strictly between S1b (stack root resolved) and S2 (bring-up), and runs only when Q2 was answered *cloud free-tier*. It accompanies the signup (best-effort browser open at `https://kvendra.cloud`, URL always printed for headless and remote sessions, then a pause with no polling and no timeout), asks for the key with the escape hatch offered in the same message, creates the stack's `.env` when the clone does not have one yet, rewrites it, verifies the placeholder is gone, and probes the key against the live embeddings endpoint before anything is brought up. The wizard accompanies the signup; it does not create the account and does not mint the key — that needs an already-authenticated caller.
  - **Detect first, then decide how many lines to rewrite.** "Only the key line changes" holds for a `.env` freshly copied from `.env.example` and is false for one an earlier Ollama bring-up rewired, which is a case `/setup` reaches on its own because it is idempotent and its S1 branch (c) lands exactly there. When the file is Ollama-wired, the provider, base URL and model lines are restored to the cloud values and the now-false `# set by up.sh --with-ollama` marker is dropped. Detection matches that marker as a WHOLE LINE: `.env.example` quotes the same string inside a prose comment, so a substring match reports a pristine file as Ollama-wired.
  - **Secret hygiene, stated honestly.** The key never travels in a command line, so it is never visible to `ps`; it does appear once in the conversation transcript, and the step says so and offers the user the option of pasting it into `.env` themselves. It reaches `awk` through the environment (an `awk -v` assignment is visible in the process argv) and reaches `curl` through `--config -` on stdin rather than a `-H` argument, with the shell's `printf` builtin so no real process ever carries it. `chmod 600` runs after every rewrite, because the temp-file-plus-`mv` pattern replaces the file and its permissions; `.env` is checked as git-ignored before anything is written. Form validation rejects an empty, multi-line, whitespace-bearing, `=`-bearing or placeholder value, and only WARNS on an unexpected key prefix — the format belongs to the hosted engine, which this skill cannot re-read at runtime.
  - **Five-state probe ladder** instead of pass/fail: `2xx` continues, `401` re-asks and refuses to bring the stack up, `429` reports a valid key with an exhausted quota and continues, any other `4xx`/`5xx` is inconclusive and hands the user the code plus the first ~200 characters of the body, and a transport failure reports no verdict and offers to continue. Only `401` blocks: a probe that stopped the wizard behind a corporate proxy would be worse than no probe.
  - All rewrites use the portable `awk`-into-a-temp-file-then-`mv` pattern the stack's own start script uses, never the in-place flag of `sed` (BSD/macOS and GNU disagree on its argument).
- **Cloud path branches on "do you already have Pro?"** — C1 (account exists) guides `/mcp` and verifies; C2 (no account) opens `https://kvendra.ai`, states that the wizard neither creates the account nor handles payment, pauses, and then falls into C1. Carries an explicit disclaimer that **the wizard does not authenticate**: the OAuth 2.1 + PKCE cycle is driven by Claude Code, and `/mcp` is a slash command the user types.
- **The two domains are distinguished up front, in Q1/Q2** rather than only when a verify fails: `kvendra.ai` is the Pro account for the hosted KB engine, `kvendra.cloud` is a free embeddings key for a self-hosted stack. A free signup is not a way into the hosted KB, and the tier note in the cloud path spells out that difference next to the `403 forbidden_tier` case.

### Fixed

- **S2 passed the Ollama flag unconditionally, in BOTH branches of Q2.** This is the bug the rest of the increment is built around, not a nicety: anyone who chose cloud free-tier ended up with the Ollama container running, `mxbai-embed-large` downloaded, and their embeddings key inert — with no warning at all, because the start script's placeholder warning is itself suppressed when that flag is passed. S2 now has two blocks and the flag appears only in the Ollama one. Writing the key without making the flag conditional would have fixed nothing.
- **Q2 told the user to export the key before bring-up. That never worked** and has been removed: the start script sources `.env` after parsing its flags, so the value read from the file overwrites the exported one, and Compose then interpolates the placeholder. The skill now says explicitly that the export does not work, so the instruction does not come back.
- **S1 branch (c) "reconfigure embeddings" was an empty promise** — it is now a real path that re-enters Q2 and performs an actual rewire, including the Ollama-to-cloud direction.
- **S6 verified the wrong server on the self-hosted path.** The read test was written with the `kvendra-cloud` tool namespace for both paths, so a self-hosted verify probed the cloud server or failed confusingly. There are now two verify blocks, one per namespace, and the claim that "the read test is identical" is gone.
- **`.mcp.json` published an internal ops instruction pointing at a file that does not exist.** The `kvendra-cloud` description no longer tells readers to promote a Free user to Pro with an AWS CLI snippet in `docs/SETUP-PRO.md` (no such file is in the repo). "Pro tier required" stays — it is honest user-facing information that prevents a baffling 403 — and now points at `https://kvendra.ai`. The tool count is corrected from 14 to 20, and the load-bearing note about the server name and `Local > Plugin` scope precedence is preserved verbatim.
- Marketplace entry said "29 skills"; the plugin ships 28.

### Changed

- The self-hosted section heading drops "+ local-embeddings": the flow now covers both embeddings backends.
- `## Required output` gains three rows: `Embeddings backend`, `Embeddings key` (WIRED / KEPT_EXISTING / PASTED_BY_USER / SKIPPED) and `Key probe`.
- Test fixtures extended from 54 assertions to cover the new surface: the four `.env` scenarios (pristine, real key already present, Ollama-wired, missing file), the marker false positive, idempotency, permissions after every rewrite, the git-ignore gate, the placeholder check, the conditional flag in S2, document order and wording, the probe under a mocked `curl` (including an assertion that the key does NOT appear in the recorded argv), and the manifests. The bring-up snippet extractor is now anchored to the S2 section instead of to the first `curl` line in the file, so a later step that also uses `curl` cannot capture it by accident.

### Refs

- REQ: `REQ-KVD-SKILLS-317B7B` (`## Increment v1.3`, `AC-V13-1..27`) · ISSUE: `ISSUE-KVD-SKILLS-75BFCC` · REL: `REL-KVD-SKILLS-1.13.0` · ROAD: `ROAD-KVD-SKILLS-C20D24`
- Built via `/new-feature` pipeline `TXN-KVD-20260908-002` (zero-gate). Consumes `IF-KVD-ENTERPRISE-25BF5A` v1.0.4 (`POST /v1/embeddings`, the `kvendra-embedding-v1` model alias and the `kvd_live_*` key format); no interface is modified.
- Still deferred: programmatic signup (a backend feature, explicitly discarded by the owner), removal of the bundled cloud MCP preconfig, the no-restart pattern, and the Free tier gating of the hosted KB. No change to `kvendra.dev`.

## [1.12.0] — 2026-09-08 — /setup locates or clones the reference stack

### Added

- **`/setup` step S1b — reference-stack root resolution.** The self-hosted path no longer assumes the session already sits inside a reference-stack clone: the wizard detects an existing clone (walking up from the cwd, then a canonical `kvendra-reference-stack/` subdirectory, then the sibling `../kvendra-reference-stack`, then subdirectory candidates), and otherwise asks where to place one and clones it. Idempotent: an existing clone is reused, never re-cloned or overwritten. The whole self-hosted onboarding now happens inside Claude Code, with no terminal step.
  - **Detection predicate**: a single shared check, reused by every branch, that demands three signals — `docker-compose.yml`, `scripts/up.sh`, and a `kvendra-platform` service declared inside that compose file. The third signal is what keeps the wizard from adopting the user's own repository: the first two match any project that happens to ship a Compose file and a start script, and a resolved root is used with no confirmation, so a two-signal predicate would run the *user's* `scripts/up.sh` with `--with-ollama`. The service name is the one S3 addresses, so it is the signal with the fewest false positives.
  - **Sibling branch**: the side-by-side workspace layout (the user's repository and the stack as sibling directories under one root) is detected instead of reported as "nothing found", which previously led to a second clone under `$HOME`.
  - **Guard against polluting the user's repo**: when the cwd is a git repo that is *not* the reference stack, the wizard refuses to clone inside the work tree (an embedded repo would dirty `git status`) and defaults the destination to `$HOME` instead, only cloning inside after an explicit confirmation plus a `.gitignore` warning.
  - **Destination safety**: rejects the filesystem root, `$HOME` itself, system directories and the read-only plugin cache; stops instead of overwriting a non-empty destination; warns on cloud-synced paths (the stack writes a `.env` in the clone root) and on awkward path characters; checks parent writability and free disk space before touching the disk.
  - **Supply-chain hygiene**: the clone URL is a constant of the skill and never parametrizable from context (org typosquat vector), `GIT_TERMINAL_PROMPT=0` plus a neutralized credential helper fail fast instead of hanging on a credential prompt, and the resolved URL and commit are displayed before the wizard executes `scripts/up.sh` from the clone. Partial clones are cleaned up only when the wizard created the directory.
- **Bootstrap exemption rationale** documented in the skill: `/setup` cannot read its own recipe from a KB STD because its job is to create the KB connection, so the detection and clone logic is inlined by design, not by omission (`ADR-KVD-SKILLS-BB0E8A`).

### Changed

- **S2 and S3 now operate against the absolute stack root** resolved in S1b instead of the current working directory. This fixes a pre-existing bug: with the platform already healthy but the session outside the clone, S2 skipped the bring-up and S3's token extraction failed. `up.sh` is invoked by absolute path (it relocates itself), while the Compose calls are wrapped so they run from the stack root inside the same Bash invocation.
- **Stack collision detection** added to the already-up branch: a healthy port with no containers under the resolved root means another stack owns it, so the wizard stops and explains it rather than proceeding.
- **`curl` added to the S1b-1 prerequisites gate**, with its own diagnosis alongside `git` and `docker`. It is a hard dependency of S2 (the `/healthz` probe) and of the stack's own `up.sh`: absent, the probe exits 127, the `||` operator reads that as "not healthy", and the wizard fires the bring-up over a stack that may already be running.
- Test fixtures extended from 7 to 54 assertions, including a mock that records its own working directory to prove cwd independence, plus the full S1b resolution matrix. Mutation testing covers the load-bearing lines of S1b-1, S1b-2, S1b-4, S2 and S3 — 15 mutants (each of the three detection signals and each detection branch, the `$HOME` and system-directory rejections, the deliberate absence of `/opt` from that list, the destination normalisation, the parent-writability guard, the `curl` prerequisite, the absolute-path invocation of the start script, and the `cd` on each of the two Compose commands), all 15 red. One of them — dropping the `docker-compose.yml` existence test while keeping the service grep on that same file — is behaviourally equivalent to the original, so it is pinned by a textual drift assertion rather than by a fixture.

### Refs

- REQ: `REQ-KVD-SKILLS-317B7B` (`## Increment v1.2`, `AC-V12-1..12`) · ISSUE: `ISSUE-KVD-SKILLS-C6B6D3` · REL: `REL-KVD-SKILLS-1.12.0` · ROAD: `ROAD-KVD-SKILLS-C20D24`
- Built via `/new-feature` pipeline `TXN-KVD-20260908-001` (zero-gate). Companion copy update on kvendra.dev (`CMP-KVD-DEV`): the onboarding no longer shows a terminal step.
- Out of scope, still deferred to v1.1 of the wizard REQ: the no-restart pattern, removal of the bundled cloud MCP preconfig, and cloud/OAuth automation. The restart caveat is unchanged.

## [1.11.0] — 2026-06-30 — New /setup onboarding wizard (MVP self-hosted-local)

### Added

- **NEW skill `/setup`** — "the Quickstart in a skill". A user-invocable, no-TXN onboarding wizard that connects Claude Code to a Kvendra backend and chains to `/onboard-project`. Q1 cloud (KB-managed) vs self-hosted; Q2 (self-hosted) embeddings local (Ollama) vs cloud free-tier. The MVP fully automates the **self-hosted + Ollama** path; the cloud-KB (OAuth) and cloud-embeddings branches give honest instructions/derivations (full automation → v1.1).
  - **Pattern B** (additive, backwards-compatible): registers a separate `kvendra-platform` MCP server (`http://localhost:7777/mcp`, Bearer token read from the reference-stack container); the bundled `kvendra-cloud` server is left untouched, so existing cloud users keep their onboarding. The backend-agnostic plugin cleanup (parametrized bundled MCP + `/reload-plugins` no-restart) is deferred to v1.1.
  - Robust token extraction via `docker compose exec -T kvendra-platform cat /data/auth.token` (retry); reference-stack bring-up with `up.sh --with-ollama`. Idempotent (`claude mcp list` first). Honest restart caveat (no false no-restart promise) and honest self-hosted→cloud migration guard (re-embedding required, no export/import).
- New offline test fixtures `tests/setup/run-fixtures.sh` (mock docker+claude; drift-guarded against the SKILL.md).

### Refs

- REQ: `REQ-KVD-SKILLS-317B7B` (consultancy 2026-06-25 + 2026-06-30) · ISSUE: `ISSUE-KVD-SKILLS-9B265B` · TEST: `TEST-KVD-SKILLS-46469C`, `TEST-KVD-SKILLS-56BD65` · REL: `REL-KVD-SKILLS-1.11.0`
- Built via `/new-feature` pipeline `TXN-KVD-20260630-001` (zero-gate). Validator professional 7/7 ACs, 0 defects; lint 4/4; fixtures 7/7.

## [1.8.0] — 2026-06-15 — Decision-key adoption in ADR/IF writer skills (Paso C)

### Added

- **Decision key for gated classes (ADR / IF)** (Paso C of the guarded-update rollout): the writer skills that create or update an `ADR` or `IF` (`planner`, `consultancy`, `onboard-project`, `interface-validator`, `updater`) now carry a canonical **Decision key for gated classes** rule in their `## Kvendra rules (summary)` — set `metadata.decision = {key, value}` (ADR: `<domain>.<topic>` → position taken; IF: `interface.<wire-name>` → wire version). With the flag ON the engine rejects a gated create/activate lacking `decision.key` (`decision_required`) and surfaces same-`key`/different-`value` clashes (`decision_conflict`). `GLO`/`REQ` are intentionally NOT gated (scope narrowed — see `ADR-KVD-ENTERPRISE-015CA8`). **Flag-OFF-safe**: the added metadata is inert until `KB_DECISION_GATE_REQUIRED` is flipped.

### Refs

- ISSUE: `ISSUE-KVD-SKILLS-8F1E0D` · ADR: `ADR-KVD-ENTERPRISE-015CA8` (gate rescope to ADR(accepted)+IF; GLO/REQ warn-only) · REQ: `REQ-KVD-ENTERPRISE-7EC119` (AC-DECISIONKEY-REQUIRED-1)
- Engine (rescope, shipped staging): `ISSUE-KVD-ENTERPRISE-F801E5` (commit `7b99d2f`, `UPDATE_COMPLETE`) · corpus backfill of 47 ADR + 12 IF done same session (consultancy 2026-06-15).
- Enables the flip of `KB_DECISION_GATE_REQUIRED` once this version is installed (`/plugin update`) and adoption is verified. Follow-up: a `lint-skill-md` decision-key adoption check (analogous to the 1.7.0 CAS check) is deferred.

## [1.7.0] — 2026-06-14 — Guarded-update CAS adoption in writer skills (Paso B)

### Added

- **Guarded update (CAS) adoption** (Paso B of the guarded-update rollout): the 7 writer skills that call `entity_update` (`updater`, `release-manager`, `to-do`, `onboard-project`, `incident-manager`, `doc-indexer`, `consultancy`) now carry a canonical **Guarded update (CAS)** rule in their `## Kvendra rules (summary)` — capture `version` from the preceding read, send it as `expected_version`, and reconcile + bounded-retry on `409 VERSION_CONFLICT`. Makes the engine's optimistic lock effective end-to-end (the lock is ignored when `expected_version` is absent → last-write-wins). Client side of `IF-KVD-ENTERPRISE-060D2B` v1.3.
- **`lint-skill-md` guarded-update CAS adoption check**: any `SKILL.md` issuing an `entity_update(` call must carry the canonical rule — keeps adoption at 100% as new writer skills are added (the verifiable equivalent of the adoption gate before flipping `KB_TEAM_CAS_REQUIRED`).

### Refs

- ISSUE: `ISSUE-KVD-SKILLS-F438CE` · REQ: `REQ-KVD-ENTERPRISE-7EC119` (Paso B / Fase 1a) · IF: `IF-KVD-ENTERPRISE-060D2B` v1.3
- Backend (Paso A, shipped): `ISSUE-KVD-ENTERPRISE-C16A4E` (commit `9451a50`) · TXN: `TXN-KVD-20260614-004`
- Enables the Paso C flip of `KB_TEAM_CAS_REQUIRED` once adoption is verified. Enforcement-scope follow-up (Pro/Team/Enterprise): `ISSUE-KVD-ENTERPRISE-9C1D6E`.

## [1.6.0] — 2026-06-11 — Pipeline-autonomy schema v2: zero-gate mode + /loop integration

### Highlights

Pipeline-autonomy **schema_version 2**: a project can now declare `gates.new-feature: none` and `gates.bug: none` (**zero-gate mode**) — zero mandatory conversation pauses. The orchestrator still runs the exact same gate evaluation as single-gate, but auto-resolves every REVIEW signal with the most conservative viable option and records it in an auditable **AUTONOMY_LOG** (progress output + PHASE 5b ISSUE under `## Autonomy log (zero-gate)`, or the `txn_cancel` reason). An **inviolable hard floor** pauses even in zero-gate mode: no-go-list ops (production deploy, real registry publish, vault/allowlist mutation, destructive git/AWS), recurring cost impact > 20% of budget, and security-tagged changes failing exhaustive validation.

New `backlog_chaining` key: with zero-gate + a declared backlog scope (milestone tag, ROAD id or ISSUE list), `/new-feature` chains the next open backlog item after each `txn_activate` — pairing with the harness `/loop` for unattended milestone sessions. Pacing belongs to the harness; the skill never busy-waits.

Opt-in and backwards compatible: v1 payloads are consumed unchanged; absent STD = dual-gate legacy behaviour; an unknown `gates.*` value resolves to the most conservative mode (forward compatibility).

### Added

- **Zero-gate mode** (`gates.new-feature: none`, schema v2) in `/new-feature`: AUTONOMY GATE RECORD replaces the consolidated gate (same PROCEED/REVIEW criteria, auto-resolve-and-log), early-escalation signals auto-resolve except the hard floor, `AUTONOMY GATE — auto-approved | auto-resolved: N signals | HARD FLOOR pause: <reason>` progress line.
- **Zero-gate mode for `/bug`** (`gates.bug: none`, schema v2): the three stop rules auto-resolve with documented conservative strategies (infra work → blocked ISSUE; multi-component fixes → component-by-component; newly-surfaced bugs → extra PHASE 3 analyzer items or follow-up ISSUE).
- **AUTONOMY_LOG** (`autonomy_log: true`, v2 default): one line per auto-resolved signal (`<signal> → <resolution> — <rationale>`), shown in progress output and persisted into the PHASE 5b ISSUE (or `txn_cancel` reason).
- **Hard floor (never configurable)**: no-go-list op required / recurring cost > 20% / security-tagged change failing exhaustive validation — pauses in every mode. Validation criterion failing 3× in zero-gate: blocked ISSUE + continue when non-core, `txn_cancel` when core.
- **`backlog_chaining`** in `/new-feature`: chain the next open item of the declared scope after `txn_activate` (fresh policy read, fresh TXN). Stops on empty scope, hard-floor pause, 2 consecutive blocked items, or budget exhaustion.
- **Patient-polling guidance in `/deploy`**: long external convergence waits (CloudFormation, CloudFront, DNS/cert) poll read-only with ≥30s backoff, never abort early, and delegate pacing to the harness when recurring scheduling (e.g. `/loop`) is available.
- **Autonomous-sessions section in `/user-help`**: zero-gate + `/loop` pattern documented (chaining inside a session, harness re-invocation across sessions).

### Changed

- Most-conservative-wins merge extended: `dual` beats `single` beats `none`; `default` beats `none` in `gates.bug`; `false` beats `true` in `backlog_chaining`; unknown gate values resolve to the most conservative mode.
- Progress header now reports `autonomy: zero-gate | single-gate | dual-gate (policy: <STD-id> v<N> | defaults)`.

### Refs

- REQ: `REQ-KVD-SKILLS-CB8D16` (sibling of `REQ-KVD-SKILLS-3C218A`) · ADR: `ADR-KVD-SKILLS-5B6BBD`
- ROAD: `ROAD-KVD-SKILLS-C20D24` · STD: `STD-KVD-18F1EB` v2 (STD-KVD-PIPELINE-AUTONOMY)
- TXN: `TXN-KVD-20260611-001` · First use case: M2.5 Team workspace views unattended test session

## [1.5.0] — 2026-06-09 — Declarative pipeline-autonomy mode

### Highlights

Declarative pipeline-autonomy mode for the orchestrators. A project can now opt in — via a `STD-<PROJ>-PIPELINE-AUTONOMY` policy entity discovered by tag (`scope:pipeline-autonomy`) — to a faster pipeline shape: a single consolidated gate for `/new-feature`, parallel execution lanes, pre-loaded subagent context (CONTEXT_PACK) and informational SLA reporting.

Opt-in semantics: **no STD = byte-identical 1.4.0 behaviour**. The Step 0.5 discovery query returning 0 results selects the legacy defaults (dual gate, serial frontend/deploy, no context pack, no SLA report, validator level `auto`) with no error and no retry.

### Added

- **Single consolidated gate for `/new-feature`** via `gates.new-feature: single`: PHASE 0 no longer pauses (early-escalation signals still fire BEFORE the planner launches), and PHASE 1 presents REQUIREMENTS_REPORT + SPEC + a PROCEED/REVIEW recommendation in one mandatory pause covered by a single user decision.
- **STD-PIPELINE-AUTONOMY policy discovery (Step 0.5)** in `/new-feature` and `/bug`: one tag query, PROJ-level row + optional CMP-scoped row merged per key with most-conservative-wins.
- **Enforced multi-Agent parallel analyzers in `/bug` PHASE 3**: N bugs = N Agent calls in ONE single message; sequential launches are a protocol violation. `parallelize.analyzer_per_bug: false` forces serial execution (debug aid).
- **Optional frontend-parallel-to-deploy** in `/new-feature` PHASE 3/4a, gated by `parallelize.frontend_with_deploy: true` AND the planner's new `frontend_deploy_independent: yes` flag (new "Execution constraints" block in the SPEC output).
- **Context pack for subagents** (`context_pack: true`): one CONTEXT_PACK (loaded_at + txn_id + PRJ/CMP/IF/GLO/STD digests + Sources line of `entity_id@version` pairs) prepended to every subagent launch as pre-loaded KB context.
- **Validator level by change type**: precedence explicit user override > `validator_level_by_type` keyed by REQ/ISSUE type tags (hotfix → basic, feature → professional, security → exhaustive) > `validator_level_default` (`auto` = current heuristic). The `validator` skill honours the orchestrator-resolved level passed via args.
- **Non-blocking pipeline SLA report** (`sla_report: true`): wall-clock duration vs the pipeline SLA target after `txn_activate`, informational only; skips silently when no `scope:pipeline` SLA is found.

### Refs

- REQ: `REQ-KVD-SKILLS-3C218A` · ADRs: `ADR-KVD-SKILLS-BB0E8A`, `ADR-KVD-SKILLS-D0CC0A`
- ROAD: `ROAD-KVD-SKILLS-C20D24` M2.x
- STD: `STD-KVD-18F1EB` (STD-KVD-PIPELINE-AUTONOMY)
- SLAs: `SLA-KVD-SKILLS-27FE18` (/new-feature ≤45 min single-gate), `SLA-KVD-SKILLS-907E53` (/bug ≤30 min)

## [1.4.0] — 2026-05-29 — Break-glass bypass: hook v2 honors signed, scoped, expiring grants (REQ-KVD-SKILLS-41032D)

### Highlights

Operational break-glass valve for the PreToolUse hook. When a workspace opts in (`break_glass.enabled: true` in `.kvendra-protected`), an operator can grant a **signed, scoped, time-boxed bypass** of the broker enforcement via the CLI (`kvendra bypass --ttl <dur> --ops <prim.op>`), without breaking the zero-knowledge model. The broker remains the normal path for credentialed writes; the bypass is exceptional, cryptographically verifiable, fail-closed and audited.

Backwards-compatible by default: with `break_glass` absent or `enabled: false` the hook behaves **identically to 1.3.0** — zero overhead, no new code path exercised (NFR-COMPAT-1, asserted by the `break-glass-disabled` fixture with `verify-calls=0`).

### Added

- **Hook v2 conditional grant verification** (`scripts/block-unsafe-ops.sh`): after a real block-hit in `strict`/`hybrid` with `break_glass.enabled`, the hook invokes `kvendra verify-grant` (stdin JSON). Exit 0 → allow (with a `[KVD-PROTECTED] break-glass ACTIVE … Audited.` visibility line); exit ≠0 → block with the reason appended (`Break-glass: none|expired|out-of-scope|invalid-signature|unavailable`). **Conditional invocation** keeps the common path at 0ms overhead (p95 1–2ms measured).
- **Fail-closed when `kvendra` is absent** from PATH at the moment a verify is needed (unlike the `jq`/`awk`-missing transport which stays fail-open).
- **`break_glass` YAML reader**: the awk policy parser now reads the nested `break_glass: { enabled, pubkey_ed25519, grant_path }` mapping (additive; `schema_version` of the file unchanged — IF-KVD-SKILLS-BROKER-POLICY 1.0→1.1).
- **`sync-claudemd`**: pins the ed25519 public key into `.kvendra-protected.break_glass.pubkey_ed25519` from `kvendra grant-pubkey` and recomputes the checksum (Step 6.3b).
- **Hook test fixtures**: `break-glass-scope`, `break-glass-failclosed`, `break-glass-failclosed-nobin`, `break-glass-disabled`, plus a two-leg latency benchmark (TEST-LAT-1) and an opt-in real-binary e2e (`e2e-real-binary.sh`).

### Refs

- REQ: `REQ-KVD-SKILLS-41032D` · ADR: `ADR-KVD-SKILLS-D0CC0A`
- IFs: `IF-KVD-SKILLS-GRANT-VERIFY` v1.0 (new), `IF-KVD-SKILLS-BROKER-POLICY` 1.1, `IF-KVD-SKILLS-HOOK-CONTRACT` 1.1
- ROAD: `ROAD-KVD-SKILLS-C20D24` M2
- Sibling release: `REL-KVD-CLI-0.6.0` (CLI `bypass`/`protect`/`grant-pubkey`/`verify-grant` subcommands)
- Requires CLI ≥ 0.6.0 installed for the break-glass path; without it, opted-in workspaces fail-closed.

## [1.3.0] — 2026-05-28 — Capabilities discovery stable: onboard-project Step 1.5 + Step 3.x + STD-TPL library activated (REQ-ECDAE9 complete)

### Highlights

Stable consolidation of the `REQ-KVD-ECDAE9` (Capabilities discovery system) alpha line. Ships the runtime-consumer side of the architectural loop: the `onboard-project` skill now performs broker discovery (Step 1.5) and asks per-component archetype questions (Step 3.x D1/D2/D3) to drive deploy/test/publish playbook generation from the new STD-TPL library.

Combined with the alpha line (1.3.0-alpha.1 release-manager hook + IF-MANIFEST schema-doc; 1.3.0-alpha.2 version skill query fix), this REL closes the MVP scope of REQ-ECDAE9: any future Kvendra project can be onboarded with deploy/test archetype playbooks (S3+CDN, SAM-Lambda, Docker-Registry, Playwright, Cargo) without touching the plugin.

### Added

- **`onboard-project` Step 1.5 — broker discovery** (lines ~60-130, +90 LoC): runs `kvendra --version` to detect CLI presence; if installed, invokes `kvendra capabilities` and compares with the project's `IF-<PROJ>-CLI-PRIMITIVES-MANIFEST`. Persists the snapshot to `.kvendra-protected.broker_capabilities_seen` (new YAML section, additive — backwards-compat with hook v2's NFR-POL-7 "ignore unknown top-level keys"). Three-option fail-safe when CLI is absent (install / continue broker-less / cancel).
- **`onboard-project` Step 3.x — archetype questionnaire** (lines ~225-380, +152 LoC): per-component D1 deploy target (8 enum), D2 test framework (8 enum), D3 publish channels (9 multi-select). Mapping tables D1/D2 → `STD-TPL-*` for automated playbook clone substitution. Stubs documented for archetypes without templates yet (k8s, package-publish, vps-ssh).
- **5 MVP STD-TPL entities** (previously created as drafts in TXN-005, now active in KB):
  - `STD-KVD-FF7978` — STD-TPL-DEPLOY-STATIC-S3-CDN (extracted from `STD-KVD-WEB-A52498`)
  - `STD-KVD-21C211` — STD-TPL-DEPLOY-SAM-LAMBDA (extracted from `STD-KVD-ENTERPRISE-CD2D7A`)
  - `STD-KVD-8C9365` — STD-TPL-DEPLOY-DOCKER-REGISTRY (extracted from kvendra-platform GHA workflow)
  - `STD-KVD-AD2507` — STD-TPL-TEST-PLAYWRIGHT
  - `STD-KVD-78D18B` — STD-TPL-TEST-CARGO

### Consolidation (from the alpha line)

- **alpha.1**: release-manager skill extended with the post-release hook that auto-populates `IF-<PROJ>-CLI-PRIMITIVES-MANIFEST` after every CLI release.
- **alpha.2**: `version` skill query corrected (`tags_any: ["release","status:released"]` + drop `status: "active"` filter).
- **alpha.1 + alpha.2 + 1.3.0** together cover all MVP ACs of REQ-ECDAE9 (29/29). STRETCH (4 additional STD-TPLs + AC-LINT-2 + AC-IF-4) deferred to a follow-up REQ.

### Refs

- REQ: `REQ-KVD-ECDAE9` (MVP complete)
- ROAD: `ROAD-KVD-SKILLS-C20D24` M2 (first tracked item DONE)
- Predecessor stable: `REL-KVD-SKILLS-1.2.0` line (REQ-48062A broker-policy foundation)
- Sibling release: `REL-KVD-CLI-0.5.0` (the producer-side `kvendra capabilities` subcommand on crates.io)

## [1.3.0-alpha.2] — 2026-05-28 — version skill query fix: capture status:released RELs + drop status:active filter (REQ-ECDAE9 alpha.2)

### Fixed

- **`version` skill query** — replaced `tags_all: ["release", "scope:skills"]` + `status: "active"` filter with `tags_any: ["release", "status:released"]`. Captures RELs that follow the newer `status:released` tag convention (used by `release-manager`'s post-1.2.0 RELs) in addition to the legacy `release` tag convention. Also drops the `status: "active"` filter that was hiding RELs whose `status` field is `released` (the canonical post-publish state). Side fix: `component_id: "KVD-SKILLS"` → `"SKILLS"` (server normalises the project prefix; passing it explicitly was a no-op or warning depending on the server release).
- **KB hygiene**: 3 existing RELs (`REL-KVD-SKILLS-1.2.0.1`, `1.2.0.2`, `1.3.0-alpha.1`) backfilled with the canonical `release` tag so the broader ecosystem (any tool filtering by `tags_all: ["release"]`) sees them too.

### Refs

- Origin: owner consultancy 2026-05-28 (other-session `/version` listing missed the 1.2.0.x + 1.3.0-alpha.1 RELs).
- REQ: `REQ-KVD-ECDAE9` (alpha.2 — pulido cosmético, no AC formal pendiente; mejora DX del propio skill `version`).

## [1.3.0-alpha.1] — 2026-05-28 — release-manager CLI capabilities sync hook + IF-MANIFEST schema-doc (REQ-ECDAE9 alpha.1)

### Highlights

First incremental alpha of `REQ-KVD-SKILLS-ECDAE9` (Capabilities discovery system). Extends the `release-manager` skill with a post-release hook that detects releases of CLI-type components, runs `kvendra capabilities` locally, and upserts the per-project `IF-<PROJ>-CLI-PRIMITIVES-MANIFEST` entity in the Kvendra KB. Also declares the canonical IF schema-doc (`IF-KVD-CLI-PRIMITIVES-MANIFEST v1.0`, wire_public, per-project replicated) that consumers reference.

Closes the architectural loop for `ADR-KVD-SKILLS-BB0E8A`: skills can now reason at runtime about which broker primitives exist without touching the binary. The matching CLI 0.5.0 release (with the `kvendra capabilities` subcommand) ships separately as `REL-KVD-CLI-0.5.0`.

### Added

- **`release-manager` SKILL.md** — new section "CLI capabilities manifest sync (post-release hook)" (lines 188–291). On any release of a `CMP-KVD-CLI` (or component with `component_type: cli-binary`), the skill runs `kvendra capabilities --pretty`, parses the JSON, and upserts `IF-<PROJ>-CLI-PRIMITIVES-MANIFEST` per-project. Best-effort: failures are logged as warnings and do not block the release.
- **`writes_entity_types: [REL, IF, ISSUE]`** added to `release-manager` SKILL.md frontmatter so `updater` picks up the new write surface.
- **KB schema-doc**: `IF-KVD-SKILLS-108EDC` (canonical title `IF-KVD-CLI-PRIMITIVES-MANIFEST v1.0`) declared as wire-public, per-project replicated. Validates the contract `STD-<PROJ>-BROKER-POLICY.require_broker[].primitive ⊆ primitives[].id`.

### Refs

- REQ: `REQ-KVD-ECDAE9`
- ROAD: `ROAD-KVD-SKILLS-C20D24` M2 (first tracked item)
- ADR: `ADR-KVD-SKILLS-BB0E8A` (STD playbook schema extends to capabilities discovery)
- TXN: `TXN-KVD-20260528-005`

## [1.2.0-alpha.2] — 2026-05-28 — Legacy marker drop + manual-writer agnostic (REQ-48062A second incremental alpha)

### Highlights

Second incremental alpha of `REQ-KVD-SKILLS-48062A`. Removes the
hardcoded seed strict policy + legacy marker transition fallback that
v1.2.0-alpha.1 carried for one release window. From this release the
PreToolUse hook v2 is exclusively policy-driven via `.kvendra-protected`
materialised from `STD-KVD-BROKER-POLICY`. Also folds in a small
cosmetic chore on the `manual-writer` skill to align it with the
toolchain-agnostic design used by every other skill in the catalog.

### ⚠️ Breaking advisory (legacy marker)

Workspaces that still carry only the legacy `.kvendra-workspace` empty
marker (no `.kvendra-protected`) **no longer get any enforcement
fallback**. The hook now exits 2 with a canonical `[KVD-PROTECTED]`
hard error pointing to `/sync-claudemd --policy-only`.

**Migration**: run `/sync-claudemd --policy-only` from any project root
that still relies on the legacy marker. The skill reads
`STD-<PROJECT>-BROKER-POLICY` from the Kvendra KB and writes a valid
`.kvendra-protected` to the workspace root. Verified empirically on
2026-05-26 via `ISSUE-KVD-SKILLS-571C2F` (SYNC-4, 9/9 validations PASS).

Workspaces that never carried any marker (`.kvendra-workspace` or
`.kvendra-protected`) are unaffected — the hook continues to exit 0
when no marker is found anywhere up the path.

### Changed

- **Hook v2** — removed the seed strict policy block (`SEED_BLOCK_RE`,
  `SEED_INSTALL_HINT`, `SEED_STD_ID`) and the entire Path A legacy
  transition branch. Replaced with a single 5-line hard-error path that
  emits the canonical `[KVD-PROTECTED]` message + `/sync-claudemd
  --policy-only` migration hint when only `.kvendra-workspace` is
  found. Net diff: ~−33 / +12 LoC.
- **`manual-writer` SKILL.md** — generalized the browser-MCP reference
  in Step 5: "Use Playwright MCP if installed" → "If a browser MCP is
  installed (e.g. Playwright, Puppeteer), use it; otherwise ask the
  user to provide screenshots manually or skip this section". Protocol
  rewritten in neutral prose (navigate → wait → highlight → screenshot)
  rather than `browser_*` tool-specific commands. Frontmatter intro
  description aligned the same way. Refs: `ISSUE-KVD-SKILLS-2D377E`.

### Tests

- Fixture `missing-policy-but-legacy-marker/expected.json` updated to
  assert the new hard-error stderr (`[KVD-PROTECTED] legacy marker .*
  no longer supported.*/sync-claudemd --policy-only`).
- **`run-fixtures.sh` isolation fix**: each fixture is now executed
  inside a fresh tmpdir into which the fixture's marker files are
  copied, so the hook's walk-up cannot escape into the surrounding
  workspace's own `.kvendra-protected`. Pre-fix, the test suite was
  silently fragile in any environment where the runner happened to live
  inside a Kvendra-protected workspace (which is now the canonical
  setup post-SYNC-4). No behavioural change for end users.
- All 8 fixtures + latency benchmark continue to pass (p95 = 1 ms).

### Acceptance criteria closed (this alpha)

- **AC-MARKER-4** (`REQ-48062A` Item 2) — hook reads ONLY
  `.kvendra-protected`; legacy marker triggers hard error pointing to
  the sync skill. ✅
- **AC-CLEAN-4** (`REQ-48062A` Item 6) — smoke without `kvendra-cli`
  still applies: workspaces without `.kvendra-protected` get hard error
  with broker install hint embedded by the sync skill at materialisation
  time (not hardcoded in the hook). ✅

### Traceability

- **REQ**: `REQ-KVD-SKILLS-48062A` v2 (Items 2 + 6 incremental closure).
- **ROAD anchor**: `ROAD-KVD-SKILLS-C20D24` M1.
- **Predecessor REL**: `REL-KVD-SKILLS-1.2.0.1` (broker-policy foundation).
- **Empirical pre-requisite**: `ISSUE-KVD-SKILLS-571C2F` (SYNC-4) done
  2026-05-26 — `.kvendra-protected` materialisation verified live on
  workspace KVD before the seed removal.

---

## [1.2.0-alpha.1] — 2026-05-26 — Broker-policy foundation (REQ-48062A — first incremental alpha)

### Highlights

First incremental alpha of the v1.2.0 "broker-agnostic + policy-driven
hook" iteration tracked by `REQ-KVD-SKILLS-48062A` /
`ROAD-KVD-SKILLS-C20D24` M1. Lays the **foundation** for decoupling the
27 skills from a hard `kvendra-cli` install dependency by extracting the
external-execution policy out of every `SKILL.md` and the hardcoded hook
blocklist into a first-class KB STD entity materialised locally as
`.kvendra-protected`.

This release is **non-breaking** for current users:
- Workspaces that still carry only the legacy `.kvendra-workspace`
  empty marker continue to be enforced under a hardcoded seed strict
  policy identical to the v1 hook blocklist. A deprecation warning is
  emitted on every Bash invocation in this state. The seed is removed
  in the next release.
- Workspaces that have been migrated via `/sync-claudemd --policy-only`
  (or fresh `/onboard-project`) carry `.kvendra-protected` and run
  under the policy-driven hook v2.

### Added

- `STD-KVD-BROKER-POLICY` entity (KB) — canonical external-execution
  policy playbook for Kvendra workspaces (subclass of
  `ADR-KVD-SKILLS-BB0E8A` with `playbook_type: "broker-policy"`, mode
  strict, schema_version 1).
- `IF-KVD-SKILLS-BROKER-POLICY` v1.0 (KB) — wire-public schema of the
  `.kvendra-protected` YAML payload.
- `IF-KVD-SKILLS-HOOK-CONTRACT` v1.0 (KB) — wire-public stdin/exit-code
  contract of the PreToolUse hook + canonical stderr format.
- `STD-KVD-BROKER-POLICY` appended to `PRJ-KVD.metadata.bootstrap_extras`
  alongside `STD-KVD-8F3BFB` and `STD-KVD-57DAE1`, so the policy is part
  of the session context.
- `tests/hook/` — fixture-driven unit-test suite for `block-unsafe-ops.sh`
  (≥8 scenarios incl. p95 latency benchmark).
- `help({topic:"broker-policy"})` topic declared in
  `kvendra-platform/src/tools/help.ts` (canonical schema, modes, drift
  semantics).

### Changed (foundational refactor)

- `scripts/block-unsafe-ops.sh` — full refactor to **hook v2**:
  policy-driven (reads `.kvendra-protected` YAML on every invocation),
  three modes (strict / permissive / hybrid), canonical
  `[KVD-PROTECTED]` stderr format, transition fallback for legacy
  `.kvendra-workspace` empty marker (one-line deprecation warning +
  seed strict policy identical to v1 blocklist). Pure-bash awk YAML
  reader, single pass, p95 ≤50 ms warm.
- `sync-claudemd` — extended with `--policy-only` flag. Default action
  now syncs both CLAUDE.md AND `.kvendra-protected`. Step 6 documents
  the broker-policy materialisation flow + idempotency + validation.
- `onboard-project` — creates `STD-<PROJECT>-BROKER-POLICY` as part of
  the seed entities (alongside `STD-<PROJECT>-DEPLOY-POLICY`), appends
  it to `PRJ.metadata.bootstrap_extras`, and materialises
  `.kvendra-protected` at the workspace root (Step 6.5).
- All 27 SKILL.md files — replaced the duplicated
  `## External-execution rules (MANDATORY)` block (broker primitives
  table + FORBIDDEN list + "if broker unavailable: STOP" line) with
  a 6-line canonical `## External-execution policy` pointer
  referencing `help({topic:"broker-policy"})`. Net diff ≈ -550 LoC
  across the 27 files combined.
- `.github/workflows/lint-skill-md.yml` — added
  `no-mandatory-broker-block` lint step. Negative check rejects any
  SKILL.md that reintroduces the legacy MANDATORY block; positive
  check enforces presence of the canonical pointer in every SKILL.md.

### Migration notes

- Existing workspaces continue to work — the hook v2 transition
  fallback enforces the same blocklist as v1 when only the legacy
  marker is present.
- To migrate a workspace to policy-driven mode: run
  `/sync-claudemd --policy-only` (after upgrading to v1.2.0-alpha.1).
  This materialises `.kvendra-protected` from the project's
  `STD-<PROJECT>-BROKER-POLICY`. If the STD does not exist yet, the
  skill stops with a canonical fail-safe message — define the STD
  via `/requirements-analyst` or run a fresh `/onboard-project`.
- The legacy `.kvendra-workspace` empty marker is preserved for 1
  release. It will be removed in v1.2.0-alpha.2+ once the canonical
  marker is widespread.

### KB traceability

- `REQ-KVD-SKILLS-48062A` (29 ACs) — driver REQ.
- `ROAD-KVD-SKILLS-C20D24` — v2.x hardening roadmap, M1.
- `TXN-KVD-20260526-014` — pipeline TXN.
- New STDs / IFs: `STD-KVD-D31D54` (BROKER-POLICY),
  `IF-KVD-SKILLS-840EE9` (broker-policy wire schema),
  `IF-KVD-SKILLS-2AD807` (hook contract).

## [1.1.0] — 2026-05-26 — Doc skills simplified (doc-portal heritage removed)

### Highlights

Post-REQ-629F77 cleanup driven by owner consultancy. The three documentation
skills inherited via `winking-owl-skills` (Jarvis) carried assumptions of a
custom "doc-portal" stack (multi-locale folders, `info.json`/`index.json`
schemas, `build-registry.js`, private-S3 visibility flow, Playwright login).
That stack is out-of-scope for Kvendra. This release strips it out.

### Changed (simplified)

- `doc-indexer` — full rewrite. Walks `<project>/docs/*.md` and writes one DOC
  entry per file. Idempotent (update when `metadata.file_path` matches).
  Optional path-scope argument (e.g. `docs/onboarding/`).
- `manual-writer` — full rewrite. English-source only — no multi-locale folder
  generation. Output is `docs/<topic>/README.md` + numbered section files +
  `assets/screenshots/` + Mermaid inline diagrams. Step 4 (TOC + CONSISTENCY
  BRIEF) is the mandatory pause point. Step 10 invokes `doc-indexer` to register
  the new files as DOC entries.
- `user-help` — catalogue updated: `/doc-validator` removed; `/manual-writer`
  description tightened to "English, docs/<topic>/"; `/doc-indexer` promoted
  to the DOCUMENTATION section.

### Archived

- `doc-validator` — `plugins/kvendra-skills/skills/doc-validator/` directory
  deleted. Same precedent as `translator` in REL-0.7.0: without the doc-portal
  stack the residual checks (markdown validity, DOC-entry presence, no TODOs)
  are trivially covered by standard tooling and by `doc-indexer` itself.
  Rationale captured in `PAT-KVD-E9A0E3`.

### Plugin state

- **27 active skills** (down from 28). Two archived total: `translator` (REL-0.7.0)
  + `doc-validator` (this release). Plugin manifest at `1.1.0`.

### Closed follow-up

- The "3 doc-portal STDs deferred" recorded in `ISSUE-KVD-SKILLS-14043F` (Lot 3
  tracker) is formally cancelled — the STDs will not be authored under that
  scope because the doc-portal will never be formalised as a CMP in the Kvendra
  KB.

## [1.0.0] — 2026-05-26 — Marketplace v2 (REQ-629F77 Phase 5 closure)

### Highlights

First stable release of `kvendra-skills`. The plugin is now fully in
English source language, KB/STD-driven, and ships with a CI lint that
enforces these properties going forward. Phase 4 of REQ-KVD-SKILLS-629F77
already migrated the 23 in-scope skills across v0.5.0/v0.6.0/v0.7.0;
Phase 5 (this release) adds the lint workflow, `CONTRIBUTING.md`,
deprecation notice and IF cleanup, and closes ROAD-KVD-SKILLS-A32F3C.

### Added

- `.github/workflows/lint-skill-md.yml` — CI workflow that runs on every
  PR touching `plugins/kvendra-skills/skills/**/SKILL.md`:
  - **EN-only check**: flags Spanish vocabulary, accented characters and
    Spanish-only punctuation. Whitelist with `<!-- lint-allow-es -->`.
  - **No-tech-specifics check**: flags bare command invocations outside
    fenced code blocks. Whitelists the broker primitive table
    (`kvendra.<primitive>`) and the canonical `FORBIDDEN via Bash` block.
- `CONTRIBUTING.md` — contribution guide with skill + STD playbook
  templates, frontmatter schema, subagent vs orchestrator convention and
  the full pull-request checklist.

### Changed

- `IF-KVD-SKILLS-0B3776` (Skills Plugin Format) refactored:
  - Removed references to "cline", "kvendra-skills-community", "LLM ≤14B".
  - Re-titled to "Skills Plugin Format (Claude Code .claude-plugin) v1.0".
  - Bumped from v0.1 → v1.0.
  - Tags cleaned (removed `m2-spike`, `milestone:road-716183-m2`).
  - Status remains `active`.

### Archived (KB)

- `IF-KVD-SKILLS-0BD08E` (Orchestrator Runtime v0.1) — archived. Rationale:
  cross-orchestrator runtime contract no longer applicable post strategic
  shift of 2026-05-26 (PAT-KVD-4AF89B). Claude Code is the universal
  orchestrator with superset tools; cline track deprecated
  (ADR-KVD-SKILLS-552A8F superseded).

### Deprecation

- The v1 (Spanish, partially tech-specific) SKILL.md files are FULLY
  REPLACED in this release. There is no v1 ↔ v1.0.0 compatibility shim
  because slugs are unchanged: any `/<skill>` invocation continues to
  work, the only delta is the source language (which the runtime agent
  translates back to the project's CLAUDE.md language anyway).
- The `translator` skill was archived in v0.7.0 (Phase 4 Lot 3) per
  PAT-KVD-4AF89B (runtime translation makes a dedicated translator
  redundant). Its use case is covered by `manual-writer`'s Step 11.

### Plugin state after this release

- **28 active skills**, all in English source.
- Plugin manifest: `plugins/kvendra-skills/.claude-plugin/plugin.json`
  version `1.0.0`.
- Marketplace entry: `.claude-plugin/marketplace.json` version `1.0.0`.

## [0.7.0] — 2026-05-26 — Phase 4 Lot 3: low-impact skills EN + translator archive

11 low-impact skills migrated to English (`updater`, `env-check`,
`changelog`, `to-do`, `to-do-summary`, `user-help`, `interface-validator`,
`functional-expert`, `doc-indexer`, `doc-validator`, `manual-writer`).
The `translator` skill directory was removed per PAT-KVD-4AF89B.
`user-help` received a significant content cleanup: legacy "Winking Owl"
branding removed, legacy project codes replaced with `<PROJ>` placeholders,
obsolete skill names updated, post-Phase-2/3/4 skills catalogued.

KB: `REL-KVD-SKILLS-0.7.0`, `ISSUE-KVD-SKILLS-14043F`, `TEST-KVD-SKILLS-D89748`, `TXN-KVD-20260526-010`.

## [0.6.0] — 2026-05-26 — Phase 4 Lot 2: mid-impact skills EN

8 mid-impact skills migrated to English (`planner`, `requirements-analyst`,
`implementer`, `validator`, `tester`, `analyzer`, `regression`,
`incident-manager`). Zero STDs needed — all 8 are pure subagents / KB
lifecycle managers that consume STD/TEST/REG recipes at runtime.

KB: `REL-KVD-SKILLS-0.6.0`, `ISSUE-KVD-SKILLS-E8C8DD`, `TEST-KVD-SKILLS-56C49E`, `TXN-KVD-20260526-009`.

## [0.5.0] — 2026-05-26 — Phase 4 Lot 1: high-impact skills EN

4 high-impact skills migrated to English (`consultancy`, `new-feature`,
`bug`, `release-manager`). Zero STDs needed — all 4 are pure orchestrators
or KB lifecycle managers with no tech-specific recipes.

KB: `REL-KVD-SKILLS-0.5.0`, `ISSUE-KVD-SKILLS-86CD59`, `TEST-KVD-SKILLS-6D86C5`, `TXN-KVD-20260526-008`.

## [0.4.0] — 2026-05-26 — Release introspection

Added the `kvendra-skills:version` skill for fast install-state
introspection (reads `plugin.json` + queries `REL-KVD-SKILLS-*` entities).
Retroactive `REL-KVD-SKILLS-*` entities were created for 0.2.0, 0.2.1
and 0.3.0 so the new skill has data to query.

KB: `REL-KVD-SKILLS-0.4.0`, `TXN-KVD-20260526-007`.

## [0.3.0] — 2026-05-26 — REQ-629F77 Phase 3: STD-driven deploy pilot

`kvendra-skills:backend-deploy` renamed to `kvendra-skills:deploy` and
refactored to read `STD-<PROJECT>-<COMPONENT>-DEPLOY-PROCESS` at runtime
(`ADR-KVD-SKILLS-BB0E8A`). Validated empirically via `STD-KVD-WEB-A52498`
and `STD-KVD-ENTERPRISE-CD2D7A`.

KB: `REL-KVD-SKILLS-0.3.0`.

## [0.2.1] — 2026-05-26 — Patch: tag-based KB discovery

`sync-claudemd` and `lint-claudemd` use tag-based discovery
(`PAT-KVD-577667`) instead of literal-id lookup. `force_id` is restricted
to `PRJ`/`CMP`/`REL` on the server side, so well-known canonical entities
of other types must be discovered by their tag coordinates.

KB: `REL-KVD-SKILLS-0.2.1`.

## [0.2.0] — 2026-05-26 — DX Foundations (REQ-50F9E4)

Three foundational DX skills shipped:
- `kvendra-skills:onboard-project` — interactive onboarding pipeline with
  automatic tier detection via `whoami`, creates PRJ + CMPs + GLO + STDs.
- `kvendra-skills:sync-claudemd` — regenerates a project's `CLAUDE.md`
  from the canonical template, preserving the `Particularidades` section.
- `kvendra-skills:lint-claudemd` — validates a `CLAUDE.md` against the
  canonical template.

KB: `REL-KVD-SKILLS-0.2.0`.
