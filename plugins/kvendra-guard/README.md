# kvendra-guard

Optional plugin for **Claude Code** users of the Kvendra broker and its local vault. It holds the
local hooks that shipped inside `kvendra-skills` up to 3.x, unchanged:

| Hook | Event | What it does |
|---|---|---|
| `block-unsafe-ops.sh` | PreToolUse (Bash) | Applies the broker policy of the nearest `.kvendra-protected`: commands that need a credentialed broker primitive are blocked with `[KVD-PROTECTED]`; also the built-in vault-path rule. |
| `deny-vault-paths.sh` | PreToolUse (file tools) | Denies reads and writes under the local vault directory (`~/.kvendra`, and `$KVENDRA_HOME` when set). |
| `lvr-scan-tool-input.sh` | PreToolUse (`entity_create`, `entity_update`, `work`) | Asks the `kvendra` CLI whether a KB write carries the value of a local variable. |
| `lvr-scan-subagent.sh` | SubagentStop | The same scan over a subagent's report. |
| `inbox-nudge.sh`, `session-resume-nudge.sh` | SessionStart, UserPromptSubmit | Short reminders: pending coordination messages, the session's resume pointer. |
| `communication-stop-check.sh` | Stop | Checks a reply against the communication hard floor of the skills (ADR-KVD-SKILLS-561550). |

What they need, what they read and what they send:

- **They need `jq`.** Without it they do nothing (most print a warning to say so).
- **`block-unsafe-ops.sh`**: if a signed break-glass grant is enabled in the `.kvendra-protected`
  policy, it asks the local `kvendra` CLI to verify the grant.
- **`lvr-scan-tool-input.sh` and `lvr-scan-subagent.sh`** pass the text to `kvendra vars scan` on your
  machine. On a hit, the write is denied, or the subagent is asked to send its report again, with the
  variable's key named instead of its value. They do nothing when the `kvendra` CLI is not installed.
  The second one reads the subagent's own transcript when Claude Code does not pass the report itself.
- **`inbox-nudge.sh`** runs `kvendra inbox status`, which may contact the Kvendra server (at most once a
  minute, answered from a local cache otherwise). It adds one fixed sentence to the agent's context;
  nothing read from the CLI or the server is added except a count.
- **`session-resume-nudge.sh`** adds one fixed sentence. It makes no network call and reads no files.
- **`communication-stop-check.sh`** reads the session transcript and a local data file, and asks for one
  rewrite when the final message fails the check. It never writes files or uses the network.

These hooks are **a brake, not a control**: the guarantees are the broker allowlists, the vault
encryption and the engine. Without kvendra-guard there are no local brakes; nothing else changes.

## Install

```text
/plugin marketplace add KvendraAI/kvendra-skills
/plugin install kvendra-guard@kvendra-marketplace
```

It works on its own and with `kvendra-skills` 4.0.0 or later. It is an optional local safeguard
for Claude Code; recommended if you use the local vault or the broker. Each organization chooses.
Without it there are no local brakes; the broker allowlists and the vault encryption do not change.

Codex and Antigravity: not applicable (these are Claude Code hooks). Use the client's own sandbox
and approvals.

## Tests

```text
bash plugins/kvendra-guard/tests/hook/run-fixtures.sh
bash plugins/kvendra-guard/tests/hook/run-inbox-fixtures.sh
bash plugins/kvendra-guard/tests/hook/run-lvr-fixtures.sh
bash plugins/kvendra-guard/tests/hook/run-session-resume-fixtures.sh
bash plugins/kvendra-guard/tests/hook/differential-unknown-nested.sh
bash plugins/kvendra-guard/tests/standalone/run.sh
```

The Stop hook fixtures run from `plugins/kvendra-skills/tests/communication/run.sh`, which also
checks that the hook's data agrees with the skills' communication block. The contracts are
`IF-KVD-SKILLS-840EE9` (`.kvendra-protected`), `IF-KVD-SKILLS-2AD807` and `IF-KVD-SKILLS-D4C23B`
(hooks); only the folder changed in 1.0.0.

License: MIT.
