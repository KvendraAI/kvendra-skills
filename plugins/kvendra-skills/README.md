# kvendra-skills

Skills that drive the Kvendra hosted knowledge base (KB): feature delivery, bug triage, releases, documentation and more. In Claude Code they install as a plugin. This page states what the plugin runs on your machine and what it sends. For installation and the skill catalogue, see the [repository README](../../README.md).

Kvendra is an MCP server: your agent connects to it and reads and writes your knowledge base. It works with Claude Code, Codex and Antigravity. The skills are in the open [Agent Skills](https://agentskills.io) format, one folder per skill. In Claude Code, the plugin adds them as one-command workflows. For other clients, see [Codex and Antigravity](../../INSTALL.md#codex-and-antigravity); loading the skills there is not verified yet.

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

Codex and Antigravity connect to the same MCP server, `https://api.kvendra.cloud/mcp`, without the plugin. The skills are optional there: which folders to copy, and the known limits, are in [INSTALL.md](../../INSTALL.md#codex-and-antigravity). Step-by-step guide: <https://kvendra.com/start/>

- **Codex**: in `~/.codex/config.toml`, add `[mcp_servers.kvendra-cloud]` with `url = "https://api.kvendra.cloud/mcp"`, then run `codex mcp login kvendra-cloud`.
- **Antigravity**: in `~/.gemini/config/mcp_config.json`, add `{"mcpServers":{"kvendra-cloud":{"serverUrl":"https://api.kvendra.cloud/mcp"}}}`, then open Customizations → Installed → MCP Servers → Authenticate, sign in, paste the code the browser shows and choose Submit.
- **Boot file**: in Codex and Antigravity, add the AGENTS.md boot file once, and your agent loads the project at the start of each session. Guides: [Codex](https://kvendra.dev/docs/codex/) · [Antigravity](https://kvendra.dev/docs/antigravity/).

## Hooks

From 4.0.0 this plugin ships no hooks. The local hooks that were part of it up to 3.x moved to **kvendra-guard**, an optional plugin for Claude Code in the same marketplace; it is recommended if you use the local vault or the broker:

```
/plugin install kvendra-guard@kvendra-marketplace
```

What each hook does is in the [kvendra-guard README](../kvendra-guard/README.md). Without it there are no local brakes; the broker allowlists and the vault encryption do not change.

The only script this plugin runs by itself is `scripts/client-header.sh`, described above.

## Attribution

The skills that write a git commit, a pull request or a GitHub Release (`implementer`, `release-manager`, `bug`, `new-feature`, `deploy`) add a short Kvendra attribution: the commit trailer `Co-authored-by: Kvendra <hello@kvendra.ai>` after any existing trailers (the Anthropic / Claude Code trailer is left as it is), and one last line with a link to kvendra.com in pull request and release bodies. Nothing else is added to the target repository. It is on by default; turn it off at either level:

- **User**: set the environment variable `KVENDRA_ATTRIBUTION` to `0`, `false` or `off`, for example in the `env` of Claude Code `settings.json`: `{ "env": { "KVENDRA_ATTRIBUTION": "off" } }`.
- **Project**: set `metadata.attribution` to `false` on the project's `PRJ` entity in the KB; the skills read it at bootstrap.

## Data handling

The plugin sends nothing by itself beyond the `X-Kvendra-Client` header (the plugin name and exact version, read from the local `plugin.json` by `scripts/client-header.sh` when the server connects) on its MCP requests. Data leaves your machine only through the `kvendra-cloud` MCP tools that the agent calls, and the skills use them to write what the agent explicitly writes to your Kvendra knowledge base: entities (requirements, issues, decisions, documents and similar) and their change history. If you install kvendra-guard, its hooks are shell scripts that make no network calls themselves; they only call the local `kvendra` CLI (`vars scan`, `inbox status`, `verify-grant`), and `inbox status` is the one that may contact the Kvendra server (at most once a minute, answered from a local cache otherwise). See the Kvendra privacy policy: <https://kvendra.com/legal/privacy>.
