---
name: sample
description: A sample skill with every allowed key
license: MIT
compatibility: "Claude Code (reads ~/.claude)."
allowed-tools: Read
metadata:
  kvendra-invocation: 'subagent'
  kvendra-args: "{CMP-id} [--auto]"
  kvendra-tier: "optional"
  kvendra-review: "merge-candidate"
---
Body may keep <placeholders>.
