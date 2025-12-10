---
name: task-dispatch
description: Subagent-driven task execution with quality gates. Use when executing implementation plans with independent tasks - dispatches fresh subagent per task with code review between tasks.
---

# Subagent-Driven Task Execution

Execute plans by dispatching fresh subagent per task, with review after each.

**Core principle:** Fresh subagent per task + review between tasks = high quality, fast iteration.

---

## When to Use

**Use when:**
- Executing an implementation plan (created with `plan-create`)
- Tasks are mostly independent
- Want continuous progress with quality gates

**Don't use when:**
- No plan exists yet (use `plan-validate` → `plan-create` first)
- Tasks are tightly coupled (manual execution better)
- Single small task (just do it directly)

---

## The Process

### 1. Load Plan and Populate TodoWrite

1. Find most recent plan in `./plans/current/*/`
2. Read `tasks.md` from that directory
3. Parse all lines matching `- [ ]` (uncompleted tasks)
4. Create TodoWrite with ALL uncompleted tasks:
   - First uncompleted task: "in_progress"
   - Others: "pending"
   - content: task text
   - activeForm: present continuous form

**CRITICAL:** Always populate TodoWrite before dispatching any subagents. This provides visibility into progress.

### 2. Analyze Task Dependencies

Parse tasks.md to identify parallelizable batches:

**Dependency rules:**
- Tasks in Phase N depend on Phase N-1 completion
- Tasks with `[P]` marker AND different file paths can run in parallel
- Tasks with same file path must run sequentially regardless of `[P]`
- Tasks without `[P]` within a phase run sequentially

**Build execution batches:**
1. Group consecutive `[P]` tasks that modify different files
2. Non-`[P]` tasks form single-task batches
3. Phase boundaries force batch breaks

> **Reference:** See [reference/parallel-detection.md](reference/parallel-detection.md) for detection algorithm.

### 3. Execute Tasks (DAG-Aware)

**For single-task batch:**
```
Task tool (general-purpose):
  description: "Implement Task N: [task name]"
  prompt: |
    You are implementing Task N from [plan-file].

    Read that task carefully. Your job is to:
    1. Implement exactly what the task specifies
    2. Write tests (following TDD)
    3. Verify implementation works
    4. Commit your work
    5. Report back

    Work from: [directory]

    Report: What you implemented, what you tested,
    test results, files changed, any issues
```

**For parallel batch (multiple `[P]` tasks):**
Dispatch ALL tasks in a SINGLE message with multiple Task tool calls:
```
[Single message with multiple tool calls]
Task tool: "Implement Task N1: [name]" ...
Task tool: "Implement Task N2: [name]" ...
Task tool: "Implement Task N3: [name]" ...
```

Wait for ALL subagents in batch to complete before proceeding to review.

### 4. Review Batch Work

After each batch completes, review the changes:

- Check diff against plan requirements
- Identify issues by severity:
  - **Critical** - Blocks progress, must fix immediately
  - **Important** - Fix before next task
  - **Minor** - Note for later

### 5. Apply Review Feedback

**If issues found:**
- Fix Critical issues immediately
- Fix Important issues before next task
- Note Minor issues

Dispatch follow-up subagent if needed for fixes.

### 6. Mark Complete and Sync to tasks.md

When marking a task complete:

1. Update TodoWrite (mark as "completed")
2. **Immediately edit tasks.md**: Change `- [ ]` to `- [x]` for the completed task
3. Move to next task (mark as "in_progress" in TodoWrite)

This keeps tasks.md as the source of truth, visible in git.

### 7. Final Review

After all tasks complete:
- Review entire implementation
- Check all plan requirements met
- Validate overall architecture

---

## Quality Gates

| Gate | When | Action if Failed |
|------|------|------------------|
| Task review | After each task | Fix before proceeding |
| Test verification | After each task | Fix failing tests |
| Final review | After all tasks | Address gaps |

---

## Red Flags

**Never:**
- Skip review between batches
- Proceed with unfixed Critical issues
- Dispatch parallel subagents that modify the same file (conflicts)
- Dispatch parallel subagents across phase boundaries (dependency violation)
- Implement without reading plan task

**If subagent fails task:**
- Dispatch fix subagent with specific instructions
- Don't try to fix manually (context pollution)

---

## Example Workflow

```
[Load plan, create TodoWrite]

Task 1: Implement feature X
[Dispatch implementation subagent]
Subagent: Implemented with tests, 5/5 passing
[Review changes - no issues]
[Mark Task 1 complete]

Task 2: Add error handling
[Dispatch implementation subagent]
Subagent: Added error handling, 8/8 tests passing
[Review - Important: Missing edge case]
[Dispatch fix subagent]
[Verify fix, mark Task 2 complete]

...

[After all tasks - final review]
All requirements met, ready to merge
```

---

## Integration

**Use with:**
- `plan-validate` → `plan-create` - Create plan before dispatch
- `code-test` - Subagents follow TDD for each task
- `code-implement` - Subagents apply language guidelines
- `code-review` - Review changes between tasks
- `task-completion-verify` - Verify before claiming done

---

## Reference

- [subagent-workflow.md](reference/subagent-workflow.md) - Dispatch templates and patterns
- [roles/implementer.md](reference/roles/implementer.md) - Implementation subagent
- [roles/tester.md](reference/roles/tester.md) - Testing subagent
- [roles/reviewer.md](reference/roles/reviewer.md) - Review subagent
