---
name: tester
description: Fixture skill for the skills contract checker
---

# Fixture

A skill in run-shape-allow.txt writes a task-less RUN with its own keys.

```
entity_create({
  entity_type: "RUN",
  project_id: "<PROJ>",
  title: "Smoke run (fix(a))",
  metadata: { command: "npm test", passed: <N>, failed: <N>, commit: "<SHA>" }
})
```
