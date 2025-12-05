---
name: plan-creation
description: Create comprehensive planning documents (plan.md, context.md, tasks.md) for multi-step development tasks. Use when starting large tasks, after plan acceptance, or for complex features requiring structured tracking.
---

# Plan Creation Skill

Creates structured tracking documents for complex development tasks following the project's planning methodology.

> **Reference**: See [CLAUDE.md "Starting Large Tasks"](../../../CLAUDE.md#starting-large-tasks) for full context on when and why to use plan documents.

---

## When to Use This Skill

**DO use for:**
- Complex multi-step tasks (3+ distinct phases)
- Non-trivial features requiring careful planning
- After ExitPlanMode when user accepts a plan
- Multi-phase implementation work
- Tasks spanning multiple days/sessions
- Work requiring coordination across multiple files/modules

**DON'T use for:**
- Single-file changes
- Trivial refactorings
- Simple bug fixes
- Tasks completable in < 30 minutes
- Work already tracked via TodoWrite

---

## Core Workflow

### Step 1: Determine Task Name

Derive from: git branch name, ExitPlanMode plan name, or user-provided argument.
Format: `kebab-case` (e.g., `add-temporal-joins`). If unclear, ask user.

### Step 2: Gather Context

Before creating documents: understand task goal, key files, central types, architectural decisions, and current vs target state. **Read relevant files** to ground plan in reality.

### Step 3: Create Directory Structure

```bash
mkdir -p ./plans/current/[task-name]/
```

### Step 4: Create Three Tracking Documents

Generate these files in `./plans/current/[task-name]/`:

1. **`plan.md`** - Strategic plan ([template](templates/plan.md))
2. **`context.md`** - Implementation context ([template](templates/context.md))
3. **`tasks.md`** - Work checklist ([template](templates/tasks.md))

**Template application:**
- Replace `[task-name]` placeholders
- Replace `[Date]` with current date
- Replace `[git branch name]` with actual branch
- Fill in sections based on gathered context (Step 2)
- Be specific: use actual file paths, type names, line numbers
- Include code sketches for key types

### Step 5: Create TodoWrite Items

Extract first 5-10 tasks from `tasks.md` and add to TodoWrite for immediate tracking.

**Don't load all tasks at once** - just the current phase.

### Step 6: Present Summary

Show user:
- Directory created: `./plans/current/[task-name]/`
- Three files created with brief overview
- Next action: "Ready to start with [first task]?"

---

## Document Purposes

Three documents with distinct purposes:
- **plan.md** - Strategic "why" and "how" (high-level approach, decisions, risks)
- **context.md** - Tactical "lab notebook" (key files, decisions log, learnings)
- **tasks.md** - Granular work checklist (setup, implementation, testing, QA)

See [guidelines.md](guidelines.md#the-three-document-types) for detailed breakdown of what goes in each.

---

## Best Practices

- **Be Specific**: Use concrete file paths, actual type names, code sketches
- **Be Current**: Read files first, document what exists (not assumptions)
- **Be Actionable**: Clear completion criteria, specific commands
- **Follow Project Style**: Type-driven, immutable by default, composition over inheritance
- **Keep Synchronized**: Update as you work, mark tasks complete immediately

See [guidelines.md](guidelines.md) for detailed examples and anti-patterns.

---

## Integration with Project Workflow

**Before task:**
- Plan mode active → ExitPlanMode → user accepts → invoke this skill

**During task:**
- Use TodoWrite for current phase (5-10 items max)
- Update context.md with decisions and learnings
- Mark tasks.md items complete as you finish

**After task:**
- Run `/plan.update` to sync status with git history
- Use `/plan.archive` when all work complete

**Reference tools:**
- `/plan.update` - Sync plan with git state
- `/plan.archive` - Archive completed plans
- `plan-update` skill - Gentle reminders to update

---

## Templates

Templates are located in `templates/` directory:
- [plan.md](templates/plan.md) - Full plan template with sections
- [context.md](templates/context.md) - Context tracking template
- [tasks.md](templates/tasks.md) - Task checklist template

Each template includes:
- Placeholder markers: `[task-name]`, `[Date]`, `[description]`
- Section structure following project conventions
- Inline guidance and examples
- Reference to relevant CLAUDE.md sections

---

## Scripts

**Optional automation:** `scripts/setup-plan.py`

Automates directory and file creation:

```bash
uv run .claude/skills/plan-create/scripts/setup-plan.py --task-name add-temporal-joins
```

**What it does:**
- Creates `plans/current/[task-name]/` directory
- Copies templates to target files
- Substitutes placeholders ([task-name], [Date])
- Reports created files

**When to use:** For quick scaffolding. Still requires filling in project-specific context manually.

---

## Example Invocation

See [examples.md](examples.md) for detailed workflows:
- From ExitPlanMode (plan acceptance)
- From explicit `/plan.create` command
- Autonomous invocation based on task complexity
- With script automation for quick scaffolding

---

## Success Criteria

✓ Directory created: `./plans/current/[task-name]/`
✓ Three files created with actual project context
✓ plan.md includes type sketches and architectural decisions
✓ context.md has key file paths and types documented
✓ tasks.md has phases with specific, actionable tasks
✓ First phase tasks added to TodoWrite
✓ User knows next action to take
✓ All file paths and type names are accurate (from actual codebase reads)

---

## Related Skills

- **plan-update** - Reminder skill for keeping plans current
- **plan-archival** - Archive completed plans

## Related Commands

- `/plan.create` - Explicit command to invoke this skill
- `/plan.update` - Update plan status from git history
- `/plan.archive` - Archive completed plan

---

**Philosophy**: Plan documents are living artifacts that track complex work. They're tools, not bureaucracy. Use them when they help; skip them when they don't. The overhead is minimal; the benefits (clarity, tracking, handoff, historical record) compound over time.
