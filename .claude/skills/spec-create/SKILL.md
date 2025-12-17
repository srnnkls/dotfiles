---
name: spec-create
description: Create spec documents (spec.md, context.md, tasks.md, dependencies.yaml, validation.yaml). Receives validation data from spec-validate.
---

# Spec Creation Skill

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

**If invoked after spec-validate:**
- Issue type, taxonomy coverage, and clarification log are available
- Use this data to populate frontmatter and validation-checklist.md
- Proceed to Step 2

### Step 2: Determine Task Name

Derive from: git branch name, ExitPlanMode plan name, or user-provided argument.
Format: `kebab-case` (e.g., `add-temporal-joins`). If unclear, ask user.

### Step 3: Gather Context

Read relevant files to understand: task goal, key files, central types, architectural decisions, current vs target state.

### Step 4: Create Directory and Documents

```bash
mkdir -p ./specs/active/[task-name]/
```

Generate these files:

1. **`spec.md`** - Strategic spec
2. **`context.md`** - Implementation context
3. **`tasks.md`** - Work checklist
4. **`dependencies.yaml`** - Task dependency graph (machine-readable DAG)
5. **`validation.yaml`** - Design validation record (machine-readable)

**Document scaling by issue type:**

| Document | Initiative | Feature | Task |
|----------|-----------|---------|------|
| spec.md | Full strategic | Standard | Lightweight |
| context.md | High-level | Standard | Minimal |
| tasks.md | Feature breakdown | Task breakdown | Single task |
| dependencies.yaml | Full DAG | Phase-based | Minimal/skip |
| validation.yaml | Full (7 areas + gates) | Full (7 areas) | Abbreviated (3 areas) |

**Frontmatter for spec.md:**

```yaml
---
issue_type: [Initiative|Feature|Task]
created: [Date]
status: Active
claude_plan: [path to native Claude plan file, if exists]
---
```

If a native Claude plan exists (from EnterPlanMode/ExitPlanMode), include its path in the `claude_plan` field. This links the detailed spec to its originating design document.

### Conditional Sections

Based on validation data and issue type, include optional sections:

**spec.md:**

| Section | Initiative | Feature | Task |
|---------|------------|---------|------|
| User Stories (P1/P2/P3) | Include | Skip | Skip |
| Given/When/Then Acceptance | Full | Standard | Simple |
| API Contract | Include if API work | Opt-in | Skip |
| Implementation Strategy | Include | Skip | Skip |

**context.md:**

| Section | Initiative | Feature | Task |
|---------|------------|---------|------|
| Tech Decisions | Include | Opt-in | Skip |
| Data Model | Include | Opt-in | Skip |

**validation.yaml:**

| Section | Initiative | Feature | Task |
|---------|------------|---------|------|
| Gates | Evaluate all | n/a | n/a |
| Complexity Tracking | If violations | If violations | Skip |
| Markers | Full | Full | Minimal |

**tasks.md:**

| Element | Initiative | Feature | Task |
|---------|------------|---------|------|
| Checkpoint markers | Between phases | Between phases | Skip |

**Frontmatter for tasks.md:**

```yaml
---
todofile: ~/.claude/todos/${SESSION_ID}-agent-${AGENT_ID}.json
---
```

Links the spec tasks to the Claude Code todo file for synchronization. The session and agent IDs identify the specific conversation context.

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
- Directory created: `./specs/active/[task-name]/`
- Five files created with brief overview
- Validation coverage (if from spec-validate)
- Next action: "Ready to start with [first task]?"

---

## Document Purposes

- **spec.md** - Strategic "why" and "how" (approach, decisions, risks)
- **context.md** - Tactical "lab notebook" (key files, decisions log, learnings)
- **tasks.md** - Granular work checklist (setup, implementation, testing)
- **dependencies.yaml** - Task dependency graph for parallel dispatch (machine-readable DAG)
- **validation.yaml** - Design validation record (taxonomy, clarifications, markers, gates)

See [guidelines.md](guidelines.md) for detailed breakdown.

### Native Plan Integration

If a native Claude plan exists (from EnterPlanMode), add a **Native Plan** section to `context.md`:

```markdown
## Native Plan

**Source:** `/path/to/.claude/specs/spec-name.md`

Summary of the original design:
- Goal: [brief goal from native plan]
- Approach: [key approach decisions]
- Open questions resolved: [any clarifications made]
```

This preserves the connection to the original design discussion and rationale.

---

## Templates

Located in `templates/` directory:
- [validation.yaml](templates/validation.yaml)
- [dependencies.yaml](templates/dependencies.yaml)
- [spec.md](templates/spec.md)
- [context.md](templates/context.md)

---

## Integration

**Invoked by:** `/spec.create` command
- Runs `spec-validate` first, then this skill

**Related commands:**
- `/spec.update` - Sync spec with git history
- `/spec.archive` - Archive completed spec
- `/spec.issues` - Generate GitHub issues from spec
