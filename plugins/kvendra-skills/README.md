# kvendra-skills

Claude Code plugin that drives the Kvendra hosted knowledge base (KB) with a set of skills (feature delivery, bug triage, releases, documentation and more). This page states what the plugin runs on your machine and what it sends. For installation and the skill catalogue, see the [repository README](../../README.md).

Kvendra is an MCP server: your agent connects to it and reads and writes your knowledge base. It works with Claude Code, Codex and Antigravity. The plugin and its skills are for Claude Code only, by design; in Claude Code, they add one-command workflows on top.

You need Claude Code, Codex or Antigravity with your own plan or API key. Kvendra adds the memory; it doesn't include the model.

## Install

```
/plugin marketplace add KvendraAI/kvendra-skills
/plugin install kvendra-skills@kvendra-marketplace
```

## MCP server

The plugin declares one MCP server, `kvendra-cloud`, in `.mcp.json`. It connects over HTTP to `https://api.kvendra.cloud/mcp`. Sign-in uses OAuth 2.1 with PKCE against `auth.kvendra.cloud`. A Kvendra account (hosted KB, Pro tier or above) is required; without one the skills have nothing to talk to. The URL accepts an optional suffix from the `KVENDRA_WS` environment variable (for example `?ws=acme`) so that each directory can keep a separate OAuth credential per account. When the variable is unset, the URL is exactly the one above.

The server entry sends one header, `X-Kvendra-Client: kvendra-skills/<version>` with the plugin's exact version (for example `kvendra-skills/3.0.0`), so the engine knows which plugin calls it. Claude Code sets it at connection time through the server's `headersHelper`, which runs `scripts/client-header.sh`: a small local script that only reads `.claude-plugin/plugin.json`, makes no network call, writes nothing and never prints an `Authorization` header (so sign-in stays OAuth). If the script cannot read the version, it sends no header and calls work the same. Claude Code asks for a new sign-in when a server's static headers change (observed when 2.0.0 added its header), so the server has no static header, the `headersHelper` command is a constant string and the version is computed at connection time. Expect to sign in once more after updating from 2.x (`/mcp` → `kvendra-cloud` → Authenticate). Verified with Claude Code 2.1.345: updating from 3.0.0 to a 3.0.1 test build kept the sign-in and the header followed the version. When a claude.ai Kvendra connector points at the same URL, Claude Code may use the connector instead of this server; the header is then not sent and the skills work the same.

## Use Kvendra from Codex or Antigravity

Codex and Antigravity connect to the same MCP server, `https://api.kvendra.cloud/mcp`, without the plugin. Step-by-step guide: <https://kvendra.com/start/>

- **Codex**: in `~/.codex/config.toml`, add `[mcp_servers.kvendra-cloud]` with `url = "https://api.kvendra.cloud/mcp"`, then run `codex mcp login kvendra-cloud`.
- **Antigravity**: in `~/.gemini/config/mcp_config.json`, add `{"mcpServers":{"kvendra-cloud":{"serverUrl":"https://api.kvendra.cloud/mcp"}}}`, then open Customizations → Installed → MCP Servers → Authenticate, sign in, paste the code the browser shows and choose Submit.
- **Boot file**: in Codex and Antigravity, add the AGENTS.md boot file once, and your agent loads the project at the start of each session. Guides: [Codex](https://kvendra.dev/docs/codex/) · [Antigravity](https://kvendra.dev/docs/antigravity/).

## Hooks

The hooks are declared in `hooks/hooks.json`; each runs a shell script from `scripts/`. They need `jq`; when it is missing, they do nothing (most print a warning to say so).

- **PreToolUse on Bash**: `block-unsafe-ops.sh` blocks commands that name the local vault directory (`~/.kvendra`). If the workspace has a `.kvendra-protected` policy file, it also blocks the commands that policy lists (writes and deploys that need credentials) and points to the Kvendra broker primitive to use instead. If a signed break-glass grant is enabled in that policy, it asks the local `kvendra` CLI to verify the grant.
- **PreToolUse on KB writes** (`entity_create`, `entity_update`, `work`): `lvr-scan-tool-input.sh` passes the text of the write to `kvendra vars scan` on your machine. If it contains the value of a local variable, the write is denied and the variable's key is named instead. It does nothing when the `kvendra` CLI is not installed.
- **PreToolUse on file tools** (Read, Edit, Write, MultiEdit, NotebookEdit, Glob, Grep): `deny-vault-paths.sh` denies access to the local vault directory (`~/.kvendra`, and `$KVENDRA_HOME` when set).
- **SubagentStop**: `lvr-scan-subagent.sh` runs the same local scan on a subagent's final report and, on a hit, asks the subagent to re-emit it with the variable reference instead of the value.
- **SessionStart and UserPromptSubmit**: `inbox-nudge.sh` runs `kvendra inbox status` and, when new coordination messages are waiting in the KB, adds one fixed sentence to the agent's context. Nothing read from the CLI or the server is added to the context except a count.
- **SessionStart (resume or compact)**: `session-resume-nudge.sh` adds one fixed sentence reminding the agent to read its resume pointer. It makes no network call and reads no files.
- **Stop**: `communication-stop-check.sh` checks the form of the final message (no process narration on the first line; an approval line when the message ends with a numbered choice) for sessions running the plugin's skills, and asks for one rewrite when it fails. It reads the session transcript and a local data file, and never writes files or uses the network.

These hooks are local safeguards, not security controls; the values themselves are protected by the vault and the broker in the `kvendra` CLI.

## Attribution

The skills that write a git commit, a pull request or a GitHub Release (`implementer`, `release-manager`, `bug`, `new-feature`, `deploy`) add a short Kvendra attribution: the commit trailer `Co-authored-by: Kvendra <hello@kvendra.ai>` after any existing trailers (the Anthropic / Claude Code trailer is left as it is), and one last line with a link to kvendra.com in pull request and release bodies. Nothing else is added to the target repository. It is on by default; turn it off at either level:

- **User**: set the environment variable `KVENDRA_ATTRIBUTION` to `0`, `false` or `off`, for example in the `env` of Claude Code `settings.json`: `{ "env": { "KVENDRA_ATTRIBUTION": "off" } }`.
- **Project**: set `metadata.attribution` to `false` on the project's `PRJ` entity in the KB; the skills read it at bootstrap.

## Data handling

The plugin sends nothing by itself beyond the `X-Kvendra-Client` header (the plugin name and exact version, read from the local `plugin.json` by `scripts/client-header.sh` when the server connects) on its MCP requests. Data leaves your machine only through the `kvendra-cloud` MCP tools that the agent calls, and the skills use them to write what the agent explicitly writes to your Kvendra knowledge base: entities (requirements, issues, decisions, documents and similar) and their change history. The hooks are shell scripts that make no network calls themselves; they only call the local `kvendra` CLI (`vars scan`, `inbox status`, `verify-grant`), and `inbox status` is the one that may contact the Kvendra server (at most once a minute, answered from a local cache otherwise). See the Kvendra privacy policy: <https://kvendra.com/legal/privacy>.
