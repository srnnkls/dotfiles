---
description: Create planning documents for task
---

## User Input

```text
$ARGUMENTS
```

## Task

Create comprehensive tracking documents for this development task.

**Arguments:** `$ARGUMENTS`
- Task name (optional): kebab-case identifier
- `--fast` flag (optional): Skip validation loop

---

### Default Flow (full validation)

1. **Run `plan-validate` skill:**
   - Issue type selection (Initiative/Feature/Task/Exploratory)
   - Gather context from codebase
   - Validation loop: prioritized clarifications (3-5 questions)
   - Approach selection with trade-offs

2. **Run `plan-create` skill:**
   - Create `./plans/current/[task-name]/`
   - Generate: plan.md, context.md, tasks.md, validation-checklist.md
   - Populate validation-checklist.md with brainstorm data

---

### Fast Flow (`--fast`)

Skip brainstorm, run `plan-create` directly:
- Ask for issue type only
- Create documents with `Source: fast-mode` in validation-checklist.md

Use when requirements are already well-understood.

---

> **See:** `.claude/skills/plan-validate/SKILL.md` and `.claude/skills/plan-create/SKILL.md`
