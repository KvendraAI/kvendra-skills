---
name: updater
description: Fixture skill for the skills contract checker
---

# Fixture

Check that `metadata.evidence` of each closed task lists a RUN id, then ship the REL:
`entity_update({ entity_id:"<REL id>", expected_version, status: "released" })`.
