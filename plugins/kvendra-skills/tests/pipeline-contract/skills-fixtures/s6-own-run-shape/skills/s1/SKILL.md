---
name: s1
description: Fixture skill for the skills contract checker
---

# Fixture

A skill not in run-shape-allow.txt writes its own RUN instead of `work` `record_run`.

```
entity_create({
  entity_type: "RUN",
  project_id: "<PROJ>",
  title: "Run of the tests (pass)",
  metadata: { result: "pass", command: "npm test", ref: "<SHA>" }
})
```
