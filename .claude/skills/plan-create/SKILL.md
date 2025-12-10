---
name: plan-create
description: Create planning documents (plan.md, context.md, tasks.md, dependencies.md, validation-checklist.md). Receives validation data from plan-validate or runs standalone with --fast.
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
4. **`dependencies.md`** - Task dependency graph (DAG)
5. **`validation-checklist.md`** - Design validation record

**Document scaling by issue type:**

| Document | Initiative | Feature | Task |
|----------|-----------|---------|------|
| plan.md | Full strategic | Standard | Lightweight |
| context.md | High-level | Standard | Minimal |
| tasks.md | Feature breakdown | Task breakdown | Single task |
| dependencies.md | Full DAG | Phase-based | Minimal/skip |
| validation-checklist.md | Full (7 areas) | Full (7 areas) | Abbreviated (3 areas) |

**Frontmatter for plan.md:**

```yaml
---
issue_type: [Initiative|Feature|Task]
created: [Date]
status: Active
claude_plan: [path to native Claude plan file, if exists]
---
```

If a native Claude plan exists (from EnterPlanMode/ExitPlanMode), include its path in the `claude_plan` field. This links the detailed plan to its originating design document.

### Step 5: Populate TodoWrite from tasks.md

Parse the just-created `tasks.md` and populate TodoWrite:

1. Find all lines matching `- [ ]` (uncompleted tasks)
2. Extract task content (text after `- [ ] `)
3. Create TodoWrite with up to 10 tasks:
   - status: "pending" for all
   - content: task text
   - activeForm: present continuous form (e.g., "Create X" → "Creating X")

**Example:**
```
tasks.md:
- [ ] Create implement.md command
- [ ] Create docs-implement SKILL.md

TodoWrite:
[
  {"content": "Create implement.md command", "status": "pending", "activeForm": "Creating implement.md command"},
  {"content": "Create docs-implement SKILL.md", "status": "pending", "activeForm": "Creating docs-implement SKILL.md"}
]
```

### Step 6: Present Summary

Show user:
- Directory created: `./plans/current/[task-name]/`
- Five files created with brief overview
- Validation coverage (if from plan-validate)
- Next action: "Ready to start with [first task]?"

---

## Document Purposes

- **plan.md** - Strategic "why" and "how" (approach, decisions, risks)
- **context.md** - Tactical "lab notebook" (key files, decisions log, learnings)
- **tasks.md** - Granular work checklist (setup, implementation, testing)
- **dependencies.md** - Task dependency graph for parallel dispatch (DAG structure)
- **validation-checklist.md** - Design validation record (taxonomy coverage, clarification log)

See [guidelines.md](guidelines.md) for detailed breakdown.

### Native Plan Integration

If a native Claude plan exists (from EnterPlanMode), add a **Native Plan** section to `context.md`:

```markdown
## Native Plan

**Source:** `/path/to/.claude/plans/plan-name.md`

Summary of the original design:
- Goal: [brief goal from native plan]
- Approach: [key approach decisions]
- Open questions resolved: [any clarifications made]
```

This preserves the connection to the original design discussion and rationale.

---

## Templates

Located in `templates/` directory:
- [validation-checklist.md](templates/validation-checklist.md)
- [dependencies.md](templates/dependencies.md)

---

## Integration

**Invoked by:** `/plan.create` command
- Default: runs `plan-validate` first, then this skill
- With `--fast`: runs this skill directly, skips validation

**Related commands:**
- `/plan.update` - Sync plan with git history
- `/plan.archive` - Archive completed plan
- `/plan.issues` - Generate GitHub issues from plan
