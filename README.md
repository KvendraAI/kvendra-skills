# kvendra-skills

The decisions, standards and reasons behind your project live in a knowledge base that your agent reads and writes across sessions. Kvendra is an MCP server: your agent connects to it and reads and writes your knowledge base. It works with Claude Code, Codex and Antigravity.

kvendra-skills adds one-command workflows on top. In Claude Code it installs as a plugin. From 4.0.0 its skills follow the [Agent Skills](https://agentskills.io) format, so Codex and Antigravity can load the same `SKILL.md` files: see [Use Kvendra from Codex or Antigravity](#use-kvendra-from-codex-or-antigravity).

Every change is traceable: who, when, which version and why.

```text
/plugin marketplace add KvendraAI/kvendra-skills
/plugin install kvendra-skills@kvendra-marketplace
```

The plugin is MIT-licensed and the skills are plain Markdown prompts.

You need Claude Code, Codex or Antigravity with your own plan or API key. Kvendra adds the memory; it doesn't include the model.

The hosted knowledge base needs a Kvendra account ([kvendra.com](https://kvendra.com)). Try Pro for 15 days. No card required. The trial starts with your first write to the knowledge base. Step-by-step guide: <https://kvendra.com/start/>

[kvendra-platform](https://github.com/KvendraAI/kvendra-platform): The open-source engine of Kvendra's knowledge base for AI agents.

## Capabilities

| Capability | What it gives you |
|---|---|
| **One-command workflows** | Ask your agent to run the skill `new-feature` (in Claude Code: `/new-feature`), `bug` (in Claude Code: `/bug`), `release-manager` (in Claude Code: `/release-manager`), `regression` (in Claude Code: `/regression`) or `incident-manager` (in Claude Code: `/incident-manager`): each runs a pipeline of subagents over your knowledge base. |
| **Spec tree** | A building plan: roadmap → epic → spec → task. |
| **Acceptance criteria** | Each spec carries numbered criteria: C1, C2, C3. |
| **Closed with proof** | A task closes citing a passing test run recorded after the last change, not with a promise. |
| **Decision log** | Decisions are recorded with what they replace. |
| **Session brief** | Each session starts from a handover note, and finds the work the last one left open. |
| **Boot file sync** | Your agent's instructions file is generated from the record and checked against it. |
| **Docs from the record** | `manual-writer`, `doc-indexer` and `changelog` write manuals and change reports from the knowledge base. |
| **Feedback line** | Ask your agent to run the skill `k-notes` (in Claude Code: `/k-notes`) to send suggestions, questions and bug reports to the Kvendra team; every note is shown before it is sent. |
| **Credentials out of context** | With [kvendra-cli](https://github.com/KvendraAI/kvendra-cli) installed, git, cloud and package operations run through it, and the tokens stay in its local vault. |

> **Working as a team?** On the Team plan, the same knowledge base adds workspaces, roles and permissions, approvals and a shared inbox for agents and people. [See plans →](https://kvendra.com/pricing)

---

**Skills + remote MCP server** for the Kvendra hosted knowledge engine
(<https://api.kvendra.cloud/mcp>). In Claude Code, installable through the
native `/plugin` command; in Codex and Antigravity, as skill folders.

## What's in this repo

| Slot | Content |
|---|---|
| `plugins/kvendra-skills/skills/<name>/SKILL.md` | 27 skills in the Agent Skills format, each marked `core`, `optional` or `tooling` in `metadata.kvendra-tier`: orchestrators (`new-feature`, `bug`, `incident-manager`, `release-manager`, `regression`), subagents (`planner`, `implementer`, `validator`, `tester`, `updater`, `analyzer`, …), doc + reporting (`manual-writer`, `doc-indexer`, `changelog`, `to-do`, `to-do-summary`, `user-help`), consultancy (`kvendra`, `requirements-analyst`, `interface-validator`), CLAUDE.md lifecycle (`onboard-project`, `sync-claudemd`; on Pro and above the Kvendra server's `boot_file` and `boot_check` generate and check CLAUDE.md, and `sync-claudemd` only materialises the broker policy), environment (`env-check`, `version`, `deploy`) and feedback to the Kvendra team (`k-notes`). |
| `plugins/kvendra-skills/.claude-plugin/plugin.json` | Plugin manifest (`name`, `description`, `version`, author, repo). |
| `.claude-plugin/marketplace.json` | Marketplace listing at the repo root — so a user can do `/plugin marketplace add KvendraAI/kvendra-skills` and pick up the plugin via its `./plugins/kvendra-skills` source path. |
| `plugins/kvendra-skills/.mcp.json` | Declares the `kvendra-cloud` HTTP MCP server (`https://api.kvendra.cloud/mcp`) and its one header, `X-Kvendra-Client: kvendra-skills/<version>` (the plugin's exact version, so the engine knows the client), set at connection time by `headersHelper` running `scripts/client-header.sh`, which only reads `plugin.json`; Claude Code asks for a new sign-in when a server's static headers change (observed when 2.0.0 added its header), so the command is a constant string and the version is computed at connection time. Verified with Claude Code 2.1.345: updating from 3.0.0 to a 3.0.1 test build kept the sign-in and the header followed the version. The header is optional: the engine never blocks a call without it. `/plugin install` adds it to the user's `~/.claude.json` automatically. The server is named `kvendra-cloud` (not `kvendra`) so it does not collide with users who already have the local `kvendra` CLI MCP server registered — Claude Code resolves same-name servers by scope precedence and a Plugin server is eclipsed silently by any Local server with the same name. |
| `plugins/kvendra-guard/` | Optional plugin, Claude Code only: the local hooks that shipped inside kvendra-skills up to 3.x (Bash policy from `.kvendra-protected`, vault-path deny, local-variable scans, session nudges, communication Stop check). A brake, not a control. |
| `INSTALL.md` | Install guide: hosted (Kvendra Cloud), Codex and Antigravity, and a pointer to the self-hosted docs. |
| `plugins/kvendra-companion/` | Optional second plugin: a read-only Claude Code mod that shows a band above the prompt (project, open TXNs, entities, open ISSUEs, Files usage, the `kvendra-skills` version, Claude Code consumption). See its [README](./plugins/kvendra-companion/README.md). |

## Install

```text
/plugin marketplace add KvendraAI/kvendra-skills
/plugin install kvendra-skills@kvendra-marketplace
```

Optional, the local hooks, if you use the `kvendra` broker's local vault or a
`.kvendra-protected` policy (Claude Code only):

```text
/plugin install kvendra-guard@kvendra-marketplace
```

Optional, the companion band (read-only; mods are an early-access Claude
Code feature, 2.1.287 or later):

```text
/plugin install kvendra-companion@kvendra-marketplace
```

It only reads the KB, never writes, and shows no money. Its local per-turn
usage log is off unless `~/.claude/kvendra-companion/ENABLED` exists. Details
in [plugins/kvendra-companion/README.md](./plugins/kvendra-companion/README.md).

See [INSTALL.md](./INSTALL.md) for the full flow, including how the
OAuth/PKCE sign-in against `auth.kvendra.cloud` works.

**Upgrading from 3.x.** kvendra-skills 4.0.0 no longer ships the hooks:
they moved to the optional `kvendra-guard` plugin. See
[Upgrading to 4.0.0](./INSTALL.md#upgrading-to-400).

**Upgrading from 2.x.** kvendra-skills 3.0.0 removes `lint-claudemd` and
`sync-claudemd` no longer writes CLAUDE.md on Pro and above; after the
update you sign in once more. See
[Upgrading to 3.0.0](./INSTALL.md#upgrading-to-300).

**Upgrading from 1.x.** kvendra-skills 2.0.0 runs on the Kvendra tool
`work` and needs it on the server, and after the update you sign in once
more. See [Upgrading to 2.0.0](./INSTALL.md#upgrading-to-200) and the
[CHANGELOG](./CHANGELOG.md).

- **Hosted (Kvendra Cloud)** — step-by-step guide:
  <https://app.kvendra.cloud/docs/>
- **Self-hosted** (run your own engine) — quickstart:
  <https://kvendra.dev/docs/getting-started/>

## Use Kvendra from Codex or Antigravity

Codex and Antigravity connect to the same MCP server
(`https://api.kvendra.cloud/mcp`) and use the same knowledge base. From 4.0.0
they can also load the skills: copy or point to the folders under
`plugins/kvendra-skills/skills/` (see
[INSTALL.md](./INSTALL.md#codex-and-antigravity); not verified locally yet).
`kvendra-guard` does not apply there: use the client's own sandbox and
approvals. Step-by-step guide: <https://kvendra.com/start/>

**Codex.** Add the server to `~/.codex/config.toml`:

```toml
[mcp_servers.kvendra-cloud]
url = "https://api.kvendra.cloud/mcp"
```

Then sign in once, the same way you signed up:

```text
codex mcp login kvendra-cloud
```

**Antigravity.** Add the server to `~/.gemini/config/mcp_config.json`:

```json
{
  "mcpServers": {
    "kvendra-cloud": {
      "serverUrl": "https://api.kvendra.cloud/mcp"
    }
  }
}
```

Then open Customizations → Installed → MCP Servers and choose Authenticate on
`kvendra-cloud`. Sign in the same way you signed up, paste the code the
browser shows and choose Submit.

**Boot file.** In Codex and Antigravity, add the AGENTS.md boot file once, and
your agent loads the project at the start of each session. Guides:
[Codex](https://kvendra.dev/docs/codex/) ·
[Antigravity](https://kvendra.dev/docs/antigravity/).

## Architecture

```
Your agent (local)               api.kvendra.cloud/mcp (Lambda)
    │                                  │
    │  POST /mcp                       │
    │  Authorization: Bearer …         │
    ├─────────────────────────────────►│  → routes JSON-RPC `tools/call`
    │                                  │    to the KB engine handlers
    │  401 + WWW-Authenticate          │  → which talk to Aurora
    │◄─────────────────────────────────┤    (tenant_<id> schema)
    │
    │  /.well-known/oauth-authorization-server
    ├─────────────────────────────────►│  → metadata points to Cognito
    │                                  │
    │  OAuth/PKCE flow                 │  Cognito Hosted UI
    │  on auth.kvendra.cloud           │  (auth.kvendra.cloud/oauth2/*)
    │                                  │
    │  POST /mcp + Bearer token        │
    ├─────────────────────────────────►│
    │  ◄────── result ───────          │
```

The plugin does NOT bundle the Kvendra CLI Rust binary that handles
local primitives (`kvendra.git`, `kvendra.github`, `kvendra.aws`, …) —
those operate on your laptop's filesystem by construction and need to
run locally. The KB tools that the 27 skills invoke are 100% cloud and
work with just this plugin + a Pro account.

## Tools exposed

All are wire-public (see `IF-KVD-ENTERPRISE-004` in the Kvendra KB):

| Tool | Purpose |
|---|---|
| `entity_get` | Lookup an entity by id. |
| `entity_create` | Create a typed entity (PRJ, CMP, IF, REQ, TEST, REG, ISSUE, REL, SLA, ROAD, GLO, STD, PAT, ADR, RUN, UX, DOC, ENV, COST, CFG). |
| `entity_update` | Read-modify-write. Requires `change_summary`. |
| `entity_archive` | Soft-archive an entity. |
| `entity_related` | Outbound + inbound relations. |
| `entity_query` | Boolean filter (tags_all, tags_any, status, dates, project, component). |
| `entity_search` | Semantic search (pgvector HNSW, cosine similarity). |
| `txn_create` / `txn_activate` / `txn_cancel` / `txn_check_interrupted` | Transactional grouping for drafts. |
| `whoami` | Identity + tier + role + auth_mode. |
| `config_get` | Per-user / per-project config. |
| `help` | Static protocol topics (`bootstrap`, `naming`, `txn`, `errors`, `work`, …). |
| `work` | The work cycle, one op per call: `what_now`, `start_work`, `fill`, `pause`, `record_run`, `finish`, `confirm`, `capture`, `remember`, `record_decision`, `resolve_review`, `release`, `create_structure`. kvendra-skills 2.0.0 needs it; 2.2 also needs `record_run` and `release` with `component`. |
| `export` | Export your KB as a `tar.gz` archive (async job). |
| `check_notifications` | Pull changes other writers made to entities you reserved, plus your dispute inbox. |
| `raise_dispute` / `resolve_dispute` | Record and resolve a disagreement over an entity. |
| `approve_proposal` / `reject_proposal` | Approve or reject staged governance proposals. |
| `file_upload_init` / `file_complete` | Upload a file to Workspace Files (short-lived presigned PUT, then size/sha256 verification). |
| `file_get_url` | Mint a fresh 300 s download URL (never stored). |
| `file_list` / `file_delete` | Page the file registry (no URLs) / delete a file. |
| `k_note_submit` / `k_note_list` | Send a note (suggestion, question, bug, praise) to the Kvendra team / list your own notes and the replies (Pro+, used by `k-notes`). |
| `private_value_resolve` | Resolve up to 50 private-value keys (`cfg:resolve`). Entity reads never resolve: KB text keeps `{{cfg:<key>}}` references. |
| `boot_file` / `boot_check` | Generate the boot file (`CLAUDE.md`, `AGENTS.md`, `GEMINI.md`) from the KB / check it and local notes against the KB (Pro+; `help({topic:"boot"})`). Used by `onboard-project`. |

A self-hosted engine (Kvendra Platform) exposes a subset of these; without `work` it needs kvendra-skills 1.35.x.

## License

MIT — see [LICENSE](./LICENSE).

## Links

- Site: [kvendra.com](https://kvendra.com)
- App / dashboard: [app.kvendra.cloud](https://app.kvendra.cloud)
- API: [api.kvendra.cloud](https://api.kvendra.cloud)
- Org: [github.com/KvendraAI](https://github.com/KvendraAI)
- Contact: hello@kvendra.ai
