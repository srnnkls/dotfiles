---
name: plan-create
description: Create planning documents (plan.md, context.md, tasks.md, validation-checklist.md). Receives validation data from plan-brainstorm or runs standalone with --fast.
---

# Plan Creation Skill

Creates structured tracking documents for complex development tasks.

---

## When to Use

**DO use for:**
- Complex multi-step tasks (3+ distinct phases)
- Non-trivial features requiring careful planning
- After ExitPlanMode when user accepts a plan
- Multi-phase implementation work

**DON'T use for:**
- Single-file changes
- Trivial refactorings
- Simple bug fixes
- Tasks completable in < 30 minutes

---

## Workflow

### Step 1: Check for Validation Data

**If invoked after plan-validate:**
- Issue type, taxonomy coverage, and clarification log are available
- Use this data to populate frontmatter and validation-checklist.md
- Proceed to Step 2

**If invoked with `--fast` (standalone):**
- Ask for issue type only:

```
Header: Work type
Question: What type of work is this?
multiSelect: false
Options:
- Initiative: Strategic coordination (months)
- Feature: User-facing capability (weeks)
- Task: Implementation item (days)
```

- Create validation-checklist.md with `Source: fast-mode`

### Step 2: Determine Task Name

Derive from: git branch name, ExitPlanMode plan name, or user-provided argument.
Format: `kebab-case` (e.g., `add-temporal-joins`). If unclear, ask user.

### Step 3: Gather Context

Read relevant files to understand: task goal, key files, central types, architectural decisions, current vs target state.

### Step 4: Create Directory and Documents

```bash
mkdir -p ./plans/current/[task-name]/
```

Generate these files:

1. **`plan.md`** - Strategic plan
2. **`context.md`** - Implementation context
3. **`tasks.md`** - Work checklist
4. **`validation-checklist.md`** - Design validation record

**Document scaling by issue type:**

| Document | Initiative | Feature | Task |
|----------|-----------|---------|------|
| plan.md | Full strategic | Standard | Lightweight |
| context.md | High-level | Standard | Minimal |
| tasks.md | Feature breakdown | Task breakdown | Single task |
| validation-checklist.md | Full (7 areas) | Full (7 areas) | Abbreviated (3 areas) |

**Frontmatter for plan.md:**

```yaml
---
issue_type: [Initiative|Feature|Task]
created: [Date]
status: Active
---
```

### Step 5: Create TodoWrite Items

Extract first 5-10 tasks from `tasks.md` and add to TodoWrite.

### Step 6: Present Summary

Show user:
- Directory created: `./plans/current/[task-name]/`
- Four files created with brief overview
- Validation coverage (if from brainstorm)
- Next action: "Ready to start with [first task]?"

---

## Document Purposes

- **plan.md** - Strategic "why" and "how" (approach, decisions, risks)
- **context.md** - Tactical "lab notebook" (key files, decisions log, learnings)
- **tasks.md** - Granular work checklist (setup, implementation, testing)
- **validation-checklist.md** - Design validation record (taxonomy coverage, clarification log)

See [guidelines.md](guidelines.md) for detailed breakdown.

---

## Templates

Located in `templates/` directory:
- [validation-checklist.md](templates/validation-checklist.md)

---

## Integration

**Invoked by:** `/plan.create` command
- Default: runs `plan-validate` first, then this skill
- With `--fast`: runs this skill directly, skips validation

**Related commands:**
- `/plan.update` - Sync plan with git history
- `/plan.archive` - Archive completed plan
- `/plan.issues` - Generate GitHub issues from plan
