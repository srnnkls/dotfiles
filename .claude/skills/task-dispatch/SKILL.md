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
- Executing an implementation plan
- Tasks are mostly independent
- Want continuous progress with quality gates

**Don't use when:**
- Tasks are tightly coupled (manual execution better)
- Plan needs revision (brainstorm first)
- Single small task (just do it directly)

---

## The Process

### 1. Load Plan

Read plan file, create TodoWrite with all tasks.

### 2. Execute Task with Subagent

For each task, dispatch fresh subagent:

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

### 3. Review Subagent's Work

After each task, review the changes:

- Check diff against plan requirements
- Identify issues by severity:
  - **Critical** - Blocks progress, must fix immediately
  - **Important** - Fix before next task
  - **Minor** - Note for later

### 4. Apply Review Feedback

**If issues found:**
- Fix Critical issues immediately
- Fix Important issues before next task
- Note Minor issues

Dispatch follow-up subagent if needed for fixes.

### 5. Mark Complete, Next Task

- Mark task as completed in TodoWrite
- Move to next task
- Repeat steps 2-5

### 6. Final Review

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
- Skip review between tasks
- Proceed with unfixed Critical issues
- Dispatch multiple implementation subagents in parallel (conflicts)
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
- `brainstorm` - Design before creating plan
- `code-test` - Subagents follow TDD for each task
- `code-review-receive` - Handle review feedback properly
- `completion-verify` - Verify before claiming done

---

## Reference

- [subagent-workflow.md](reference/subagent-workflow.md) - Dispatch templates and patterns
- [roles/implementer.md](reference/roles/implementer.md) - Implementation subagent
- [roles/tester.md](reference/roles/tester.md) - Testing subagent
- [roles/reviewer.md](reference/roles/reviewer.md) - Review subagent
