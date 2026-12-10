---
name: tester
description: Fixture skill for the skills contract checker
---

# Fixture

A skill in run-shape-allow.txt writes a run with no task, with the engine's typed keys only.

```
entity_create({
  entity_type: "RUN",
  project_id: "<PROJ>",
  title: "Smoke run (pass)",
  content: "What ran (one line).",
  metadata: { result: "pass", command: "npm test", ref: "<SHA>" }
})
```
