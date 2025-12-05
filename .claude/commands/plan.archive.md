---
description: Archive completed development plan
---

## User Input

```text
$ARGUMENTS
```

## Task

Use the `plan-archive` skill to archive the specified completed plan.

**Plan name:** `$ARGUMENTS` (required - name of plan in `./plans/current/`)

Follow the plan-archive skill workflow to:
1. Verify completion status
2. Update documents with final status and Archive Notes
3. Move from `./plans/current/` to `./plans/archive/`
4. Update archive index
5. Optionally clean up git branches

> **See**: `.claude/skills/plan-archive/SKILL.md` for complete workflow and best practices.
