---
name: plan-archive
description: Archive completed development plans from ./plans/current/ to ./plans/archive/, updating documents with completion status and maintaining archive index. Use when finishing tasks or moving completed work to archive.
---

# Plan Archive Skill

Archive completed development plans with proper documentation and index maintenance.

> **Reference**: See [CLAUDE.md "Starting Large Tasks"](CLAUDE.md#starting-large-tasks) and [reference.md](reference.md).

---

## When to Use

Archive a plan when:
- All success criteria met
- Tests passing and code merged
- Ready to start new work
- Plan is "done enough" and blocking new work
- User explicitly requests archival

Don't archive when:
- Plan is actively in progress
- Blocking issues remain unresolved
- Branch has unmerged changes
- Critical checklist items incomplete (unless user confirms)

---

## Workflow

### Step 1: Validate Plan Argument

Parse plan name from command argument:

```bash
# User provides: add-temporal-joins
# Look for: ./plans/current/add-temporal-joins/
```

If not found, list available plans and ask which to archive.

### Step 2: Verify Completion Status

Before archiving, check:
- Read `{name}-plan.md` - status should be "Complete"
- Read `{name}-tasks.md` - verify critical items checked
- If incomplete, ask: "This plan appears incomplete. Archive anyway? (y/n)"

### Step 3: Pre-Archive Updates

Update documents before moving:

**In `{name}-plan.md`:**
- Set status to `Complete`
- Add `**Completed**: [Today's date]` after Started date
- Ensure all success criteria marked complete

**In `{name}-tasks.md`:**
- Update progress counter (e.g., "45/45 tasks complete")
- Update "Last Updated" to today
- Ensure Completion section fully checked

**In `{name}-context.md`:**
- Update "Last Updated" to today
- Add Archive Notes section using [templates/archive-notes.md](templates/archive-notes.md)

### Step 4: Archive the Plan

```bash
mkdir -p ./plans/archive/
mv ./plans/current/{plan-name} ./plans/archive/{plan-name}
```

### Step 5: Git Operations (Optional)

If plan has associated branch:
1. Check current branch
2. If on plan branch, ask: "Switch back to main? (y/n)"
3. Ask: "Delete plan branch `{branch}` (only if merged)? (y/n)"

### Step 6: Create/Update Archive Index

Create `./plans/archive/README.md` if doesn't exist using [templates/archive-index.md](templates/archive-index.md).

Add entry at top of Archive Index section:

```markdown
### [Plan Name] - [Today's Date]
- **Duration**: [Started] → [Completed]
- **Branch**: [branch-name if applicable]
- **Summary**: [One sentence from plan.md Overview]
- **Location**: `./plans/archive/{plan-name}/`

---
```

### Step 7: Confirm Completion

Report to user:
```
Archived: {plan-name}

  From: ./plans/current/{plan-name}/
  To:   ./plans/archive/{plan-name}/

  Files archived:
  - {plan-name}-plan.md (Complete)
  - {plan-name}-context.md (Final notes added)
  - {plan-name}-tasks.md (X/Y items complete)

  Archive index updated: ./plans/archive/README.md

  [If branch operations performed]:
  Git: Switched to main, deleted branch {branch}
```

---

## Partial Completion Handling

If archiving incomplete plan (user confirmed):
- Mark status as `Incomplete - [Reason]` not `Complete`
- In Archive Notes, clearly document what was NOT completed
- Explain why plan was abandoned/deferred
- Consider creating new plan for remaining work

---

## Archive Notes Template

See [templates/archive-notes.md](templates/archive-notes.md) for full template including:
- Summary (2-3 sentences)
- Key Outcomes (deliverables)
- Technical Debt / Future Work
- Lessons Learned

---

## Templates

- [templates/archive-notes.md](templates/archive-notes.md) - Archive Notes section for context.md
- [templates/archive-index.md](templates/archive-index.md) - Archive README template

---

## Scripts

**Optional automation:** `scripts/archive-plan.py`

Automates plan archival:

```bash
uv run .claude/skills/plan-archive/scripts/archive-plan.py --task-name add-temporal-joins
uv run .claude/skills/plan-archive/scripts/archive-plan.py --task-name refactor-views --status abandoned
```

**What it does:**
- Validates source directory exists in `plans/current/`
- Moves to `plans/archive/{YYYYMMDD}-{task-name}/`
- Creates ARCHIVE_METADATA.md with timestamp and status
- Reports completion

**When to use:** For quick archival. Still requires manually adding Archive Notes to context.md and updating archive index.

---

## Success Criteria

- Plan moved from `./plans/current/` to `./plans/archive/`
- All three documents updated with completion status
- Archive Notes added to context.md
- Archive index entry created
- User informed of next steps

---

## Integration

**Workflow:**
- During task: Use `/plan.update` to sync status
- After task: Use this skill to archive
- Result: Clean `./plans/current/`, historical record preserved

**Related:**
- Command: `/plan.archive`
- Skills: `plan-create` (creation), `plan-update` (reminder)
- Tools: `/plan.update`, `/plan.create`

---

## Reference

See [reference.md](reference.md) for archive organization guidelines and troubleshooting.
