# Install `kvendra-skills`

Three steps. Total time ≈ 5 minutes. This page covers the **hosted**
service (Kvendra Cloud); the canonical, always-current version of these
steps is <https://app.kvendra.cloud/docs/>. To run your own engine
instead, see the **Self-hosted** note at the end.

## 1. Sign up on a Pro or Team plan

The hosted Kvendra KB engine needs a Pro or Team account. Sign up at
<https://app.kvendra.cloud/signup> and pick a Pro or Team plan. If you
already have a Free account, upgrade it from
<https://app.kvendra.cloud/me/>.

The dashboard at <https://app.kvendra.cloud/kb/> shows your KB overview
once the plan is active.

## 2. Add the marketplace + install the plugin

In Claude Code:

```
/plugin marketplace add KvendraAI/kvendra-skills
/plugin install kvendra-skills@kvendra-marketplace
```

The `install` command:

- Drops the 27 skills into `~/.claude/plugins/`.
- Reads `.mcp.json` and adds the `kvendra-cloud` HTTP MCP server entry
  to `~/.claude.json`. The server is named `kvendra-cloud` (not
  `kvendra`) so it does not collide with users who already have a
  local `kvendra` CLI MCP server registered — Claude Code resolves
  same-name servers by scope precedence, and a Plugin server is
  eclipsed silently by any Local server with the same name. Tools
  appear under the `mcp__plugin_kvendra-skills_kvendra-cloud__*` prefix.
  If you connect Kvendra another way, the prefix changes: a claude.ai
  connector shows up as `mcp__claude_ai_<connector name>__*` (when it points at the same
  URL as the plugin server, Claude Code hides the plugin server as a duplicate;
  with a `KVENDRA_WS` workspace the URLs differ and both stay, and the skills
  then use the plugin server, which carries that workspace), and
  `claude mcp add <name> https://api.kvendra.cloud/mcp` as `mcp__<name>__*`.
  The skills work with any of them: they call the engine tools by their
  bare name, and the kvendra-guard hooks match any prefix.

Optional, the local hooks (Claude Code only), if you use the `kvendra`
broker's local vault or a `.kvendra-protected` policy:

```
/plugin install kvendra-guard@kvendra-marketplace
```

kvendra-guard is a brake, not a control: the broker allowlists and the
vault encryption protect your values with or without it.

## 3. First MCP request triggers OAuth

The first time a skill makes a tool call (`/kvendra-skills:to-do` is a
gentle one — it just lists open issues), Claude Code talks to
`https://api.kvendra.cloud/mcp` without a token, the server replies
401 with a `WWW-Authenticate: Bearer` header, and Claude Code follows
the OAuth metadata at
`https://api.kvendra.cloud/.well-known/oauth-authorization-server`.

That metadata points the client at the Cognito Hosted UI on
`auth.kvendra.cloud/oauth2/authorize` for the PKCE flow. A browser tab
opens, you confirm, the callback delivers an authorization code, the
client exchanges it for an access token, and from then on Claude Code
attaches the token to every `/mcp` request.

You can also start the sign-in yourself: run `/mcp`, pick
`kvendra-cloud` and choose sign in. If your session expires later, do
the same again — see
<https://app.kvendra.cloud/docs/troubleshooting/#reauth>.

## Verify

Run any of the heavy-help skills to sanity-check the wiring:

- `/kvendra-skills:user-help` — lists every available skill.
- `/kvendra-skills:env-check` — confirms the `kvendra-cloud` MCP server
  is connected and a real KB read works.
- `/kvendra-skills:to-do` — fetches your open issues from the KB.

If a call is refused because of your plan, jump back to step 1 (see
<https://app.kvendra.cloud/docs/troubleshooting/#forbidden-tier>).

## Upgrading to 4.0.0

kvendra-skills 4.0.0 makes the skills client-neutral (Agent Skills format)
and moves the hooks to the optional plugin `kvendra-guard` 1.0.0. To update,
run in your shell:

```
claude plugin marketplace update kvendra-marketplace
claude plugin update kvendra-skills@kvendra-marketplace
```

The first command refreshes the marketplace listing; the second updates the
plugin. Then restart Claude Code: `/exit` and `claude --resume`. What changes:

- **The hooks are no longer in kvendra-skills.** If you use the local vault
  or a `.kvendra-protected` policy, you can install them:
  `/plugin install kvendra-guard@kvendra-marketplace`. It is an
  optional local safeguard for Claude Code; recommended if you use the local
  vault or the broker. Each organization chooses. Without it the sessions have
  no local brakes; the broker allowlists and the vault encryption do not
  change.
  `/kvendra-skills:env-check` reports a missing guard as a warning (check 8).
- **Front-matter.** `user_invocable`, `args` and `writes_entity_types` moved
  to `metadata.kvendra-invocation`, `metadata.kvendra-args` and
  `metadata.kvendra-writes`; each skill has a `metadata.kvendra-tier`. The
  27 skills and their `/kvendra-skills:<name>` commands keep their names.
- **Forks**: the `kvendra:kb-server` block is v2 (no client prefix) and the
  lint rejects v1.
- **No new sign-in is expected.** The `kvendra-cloud` server keeps its name,
  URL and `headersHelper`; `X-Kvendra-Client` is still sent.

## Codex and Antigravity

The skills are plain folders in the [Agent Skills](https://agentskills.io)
format, one per skill: `plugins/kvendra-skills/skills/<name>/SKILL.md`. There
is no build step: copy the folders you want, or point your client at them.

- **Which skills.** Each `SKILL.md` carries `metadata.kvendra-tier`: take
  every `core` skill; `optional` skills are recommended with small models;
  `tooling` skills are for setting up and checking the environment, and
  `env-check` and `version` declare `compatibility: Claude Code` (they read
  Claude Code's own files).
- **Where.** Codex reads user skills from `~/.agents/skills/<name>/` and
  repository skills from `.agents/skills/<name>/`
  (<https://developers.openai.com/codex/skills>). Antigravity reads workspace
  skills from `<workspace>/.agents/skills/<name>/` and global skills from the
  folder its documentation names (<https://antigravity.google/docs/skills>).
  These paths come from the clients' documentation and are **not verified
  locally**; the documented global and repository paths have changed between
  versions, so check the client's skills list after copying.
- **The Kvendra server.** Connect `https://api.kvendra.cloud/mcp` as a remote
  MCP server (see the README section *Use Kvendra from Codex or
  Antigravity*), and generate the project's boot file (`AGENTS.md`) with the
  Kvendra server's `boot_file` tool. The skills call the engine tools by their
  bare name and work with whatever prefix the client adds.
- **Client header (optional).** A client that supports static headers for an
  MCP server may send `X-Kvendra-Client: <name>/<version>` (for example the
  client's name and version) so the engine can tell the client and its
  version. It is never required: the engine never blocks a call without it.
- **Subagents.** The orchestrators (`bug`, `new-feature`) run their phases as
  subagents with the client's own mechanism; without subagents, the agent
  follows each phase's `SKILL.md` inline. A skill that runs another skill
  names it as "the skill `<name>`" (see the `kvendra:delegation v2` block).
- **Boot file.** The skills read `project_id` from the Kvendra boot file:
  `CLAUDE.md`, `AGENTS.md` or `GEMINI.md`, whichever the client reads.
- **kvendra-guard does not apply.** It is a set of Claude Code hooks. In Codex
  and Antigravity use the client's own sandbox and approval settings.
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

## Upgrading to 3.0.0

kvendra-skills 3.0.0 removes `lint-claudemd`. To update, run
`/plugin marketplace update kvendra-marketplace` (Claude Code 2.1.345 has no
`/plugin update <plugin>`). Three things to know when you update from 2.x:

- **Sign in once more.** The plugin server now sends the plugin's exact
  version, `X-Kvendra-Client: kvendra-skills/3.0.0`, set at connection time
  by a small local script that only reads the plugin's `plugin.json`
  (Claude Code's `headersHelper`), instead of the static 2.x header.
  Claude Code asks for a new sign-in when a server's static headers change
  (observed when 2.0.0 added its header), so expect to run `/mcp`, pick
  `kvendra-cloud` and choose Authenticate, once (once per `KVENDRA_WS`
  account). The helper command is a constant string and the version is
  computed at connection time. Verified with Claude Code 2.1.345: updating
  from 3.0.0 to a 3.0.1 test build kept the sign-in and the header followed
  the version.
  If the script cannot read the version, it sends no header and calls work
  the same.
- **CLAUDE.md on Pro and above comes from the engine.** The Kvendra server's
  `boot_file` tool generates it from the KB and `boot_check` checks it; the
  bootstrap calls `boot_check` and its `next_step` says when to replace the
  file. `/sync-claudemd` only materialises `.kvendra-protected` there. On the
  free tier `/sync-claudemd` still regenerates CLAUDE.md from the template,
  and there is no CLAUDE.md linter any more.
- **From 2.0.x or 2.1.x:** 3.0.0 keeps the 2.2 changes, so it also needs
  `work` `record_run` (see the 2.2 note in "Upgrading to 2.0.0" below).

## Upgrading to 2.0.0

kvendra-skills 2.0.0 writes tasks, specifications, notes, decisions and
project releases through the Kvendra tool `work` (the work cycle). Three
things to know when you update from 1.x:

- **Sign in once more.** The plugin server now sends the header
  `X-Kvendra-Client: kvendra-skills/2.0.0`. Claude Code asks for a new
  sign-in when a server's static headers change (observed with this
  release), so after the update `kvendra-cloud` shows *Needs
  authentication*. Run `/mcp`, pick `kvendra-cloud` and choose
  Authenticate, once (once per `KVENDRA_WS` account). The header keeps
  that value for every 2.x release, so later 2.x updates do not ask again.
- **The server must list `work`.** Without it the skills stop before any
  write and tell you so. A session opened before the server gained `work`
  keeps its old tool list: restart Claude Code, or run `/mcp` and reconnect.
  A Kvendra server without `work` (for example an older self-hosted engine)
  needs kvendra-skills 1.35.x: there is no 1.x fallback in 2.0.0.
  `/kvendra-skills:env-check` checks both (check 2).
- **kvendra-skills 2.2 also needs `work` `record_run`.** If the skills say
  the session does not list it, the session keeps the tool list it had
  before the engine gained it: restart Claude Code, or run `/mcp` and
  reconnect. With an older Kvendra server, keep kvendra-skills 2.1.x.
- **claude.ai Kvendra connector.** If you also connected Kvendra as a
  claude.ai connector on the same URL, Claude Code may hide the plugin server
  (often in headless `claude -p` sessions) and the skills then use the
  connector. The header is not sent in that case; everything else works the
  same. `/kvendra-skills:env-check` reports it as a warning (check 1).

Open sessions load 2.0.0 only after
`/plugin marketplace update kvendra-marketplace` (or your org's sync) and
`/exit` + `claude --resume`. What changes in the pipelines is listed
in the [CHANGELOG](./CHANGELOG.md).

## Several Kvendra accounts (optional)

A token is one identity and one tenant: the server resolves the workspace
from your membership, so an account cannot be switched from inside a
session. If you use more than one account (a personal Pro plan plus one or
more Team workspaces), keep one credential per account and pick it by
directory.

The plugin's server URL is `https://api.kvendra.cloud/mcp${KVENDRA_WS:-}`.
Without the variable it expands to the plain URL, so single-account users
notice nothing. To add an account, declare a label in the
`.claude/settings.json` (or `settings.local.json`) of the directory you
work from:

```json
{ "env": { "KVENDRA_WS": "?ws=acme" } }
```

Start Claude Code **from that directory**, run `/mcp`, pick
`kvendra-cloud` and sign in **with that account**. Each distinct label is a
separate, persistent credential.

Rules worth knowing:

- Project settings are not inherited by subdirectories. Start Claude Code
  from the exact directory that holds `.claude/`.
- The label does not choose the account; the sign-in does. Confirm with
  `/kvendra-skills:env-check` (check 10 prints the real `tenant_id`).
- A `KVENDRA_WS` exported in your shell overrides every directory.
- Do not hand-edit the plugin's cached `.mcp.json`: plugin updates
  overwrite it. Since 1.16.1 the variable is part of the published URL.

## Known caveats

- **No primitives bundle**: this plugin does NOT ship the CLI primitives
  (`kvendra.git`, `kvendra.github`, `kvendra.aws`, …). Those still run
  via the `kvendra` Rust binary on your laptop in tier Free / Team
  workspace mode, and need a separate install (`brew install kvendra`
  when the formula is published — pending CLI 0.1.0 stable).
- **Self-hosted**: to run your own engine instead of the hosted one,
  follow the self-hosted quickstart at
  <https://kvendra.dev/docs/getting-started/> (for AI agents:
  <https://kvendra.dev/llms.txt>).

The canonical hosted guide is <https://app.kvendra.cloud/docs/>.
