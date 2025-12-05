---
description: Update plan status by analyzing git history
---

> ![NOTE] Only relevant, if you are currently working on a `plan`. If on doubt, check `./plan/current/*`.

## User Input

```text
$ARGUMENTS
```

## Task

Use the `plan-update` skill to intelligently synchronize the plan document with current project state.

**Arguments:** `$ARGUMENTS`

**Parsing:**
- First argument (if path-like): plan file path
- `--mode=status|content|full`: Update mode (default: status)
- `--context="..."`: Manual overrides or clarifications

Follow the plan-update skill workflow to:
1. Locate and parse plan document
2. Analyze git history since plan baseline
3. Map evidence (commits, file changes) to tasks
4. Update task status with evidence notes
5. Present summary with next actions

> **See**: `.claude/skills/plan-update/SKILL.md` for complete workflow and heuristics.
