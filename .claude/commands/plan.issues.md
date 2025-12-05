---
description: Generate GitHub issue drafts from plan or spec
---

## User Input

```text
$ARGUMENTS
```

## Task

Use the `plan-issues` skill to generate GitHub issue drafts from the specified plan or spec directory.

**Source directory:** `$ARGUMENTS` (required - path to plan or spec directory)

Follow the plan-issues skill workflow to:
1. Detect source type (plan vs spec)
2. Create `drafts/issues/` subdirectory
3. Generate initiative/feature/task markdown files with YAML frontmatter
4. Provide `create-issue.sh` script for gh CLI

> **See**: `.claude/skills/plan-issues/SKILL.md` for complete workflow.
> **Framework**: `.plan/issues/README.md` for issue management framework.
