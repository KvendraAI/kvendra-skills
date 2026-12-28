---
name: sample
description: A sample skill for the conformance fixtures
metadata:
  kvendra-invocation: "user"
  kvendra-tier: "core"
---

# Sample

Call `whoami` on the Kvendra server.

## Delegation protocol

For each PHASE, launch a subagent whose prompt starts with
"Run the skill `sample`", followed by its arguments. Subagents never call
`start_work`.
