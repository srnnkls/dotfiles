---
name: plan-update
description: Update plan documents by analyzing git history to sync task status with reality.
---

# Plan Update Skill

Synchronize plan documents with actual project state by analyzing git commits and working directory changes.

## Command Syntax

```
/plan.update [plan-path] [--mode=status|content|full] [--context="user instructions"]
```

**Arguments:**
- `plan-path` (optional): Path to plan file. If omitted, finds most recent in `./plans/current/*/`
- `--mode` (optional):
  - `status` (default): Update completion status only
  - `content`: Update plan structure based on learnings
  - `full`: Both status and content updates
- `--context` (optional): Manual overrides/clarifications

## Core Workflow

### Step 1: Locate and Parse Plan

1. **Find plan file:**
   - If path provided: use that
   - Else: search `./plans/current/**/plan.md` for most recent

2. **Parse structure:**
   - Identify task format (checkboxes, numbered lists, sections)
   - Extract tasks with current status
   - Preserve formatting

3. **Determine baseline:**
   - Use file creation time or first commit mentioning plan

### Step 2: Analyze Current State

Run git commands to gather evidence:

```bash
# Commits since plan creation
git log --oneline --since="<plan-creation-time>" --all
git log --stat --since="<plan-creation-time>" --all

# Current state
git status --short
git branch -vv

# Files changed since baseline
git diff <baseline>..HEAD --name-status
```

**Collect:**
- Commits that map to plan tasks
- Files created/modified/deleted
- Working directory changes
- Branch/sync status

### Step 2.5: Sync TodoWrite to tasks.md (if active)

If TodoWrite has entries matching plan tasks:

1. For each "completed" todo, ensure corresponding task in tasks.md is `- [x]`
2. For each "in_progress" todo, optionally mark as `- [•]`
3. Edit tasks.md to update any mismatched checkboxes

This catches any completions that weren't synced immediately during task execution.

### Step 3: Map Evidence to Tasks

For each task:

1. **Search for evidence:**
   - Commit messages mentioning task
   - Files mentioned in task were modified
   - Tests exist if task mentions testing
   - Dependencies met

2. **Determine status:**
   - `[x] COMPLETED`: Clear evidence in commits + files exist
   - `[•] IN PROGRESS`: Working directory changes or partial completion
   - `[ ] NOT STARTED`: No evidence
   - `[?] BLOCKED`: Explicit context or dependencies not met

3. **Collect evidence notes:**
   - Which commits
   - Which files changed
   - Test/build results

### Step 4: Update Plan Document

**Status mode** (`--mode=status`):

Update markers and add evidence:

```markdown
- [x] Task 1: Set up project structure
  *Completed in: c228fea, 2f069d7*
  *Files: src/feature_link/temporal.py, tests/test_errata_example.py*

- [•] Task 2: Implement core logic
  *In progress: 3 files changed in working directory*

- [ ] Task 3: Write integration tests
  *Not started*
```

**Content mode** (`--mode=content`):

Also update structure:
- Add new tasks discovered during implementation
- Break down complex tasks
- Reorder based on actual dependencies
- Add blocker notes
- Remove obsolete tasks

**User context**: If `--context` provided, apply manual overrides (takes precedence over auto-detection).

### Step 5: Present Summary

```
## Plan Update Summary

Plan: ./plans/current/refactor/plan.md
Baseline: c228fea (2025-11-06)

Status:
  ✓ Completed: 5 tasks
  • In Progress: 2 tasks
  ○ Not Started: 3 tasks

Recent Activity:
  - 8 commits since plan creation
  - 12 files modified

Next actions:
  1. Task 6: Implement validation (ready)
  2. Task 7: Add error handling (ready)
```

---

## Matching Heuristics

**Strong evidence (auto-mark complete):**
- Commit message explicitly references task
- Commit modifies exact files mentioned
- All acceptance criteria met

**Weak evidence (mark in-progress):**
- Commit touches related files
- Working directory has related changes
- Partial completion of multi-step task

**Conservative approach:** When uncertain, prefer in-progress over completed

## Best Practices

### Preserve Structure
- Keep all non-task content unchanged
- Maintain indentation and formatting
- Append evidence (don't remove existing notes)
- Don't remove user comments

### Handle Multiple Formats
- GitHub task lists: `- [ ]`, `- [x]`
- Numbered lists: `1.`, `2.`
- Sections with subsections
- Mixed formats

### Locate Plans
Search in priority order:
1. `./plans/current/**/plan.md`
2. `./.plan/**/plan.md`
3. `./dev/active/**/plan.md`

---

## Examples

```bash
# Update most recent plan status
/plan.update

# Full update with content changes
/plan.update --mode=full

# Manual override for blocker
/plan.update --context="Task 5 blocked waiting for API docs"

# Specific plan
/plan.update ./plans/current/auth/plan.md --mode=full
```

---

## Integration

- Created by `/plan.create` during "Starting Large Tasks"
- Updated regularly as work progresses
- Provides visibility into completion status
- Informs `/plan.archive` decision

**Best practice:** Run at end of each work session to keep synchronized with reality.
