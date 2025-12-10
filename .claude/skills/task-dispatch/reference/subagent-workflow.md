# Subagent Workflow Details

## Task Batching

Before dispatching, analyze tasks.md for parallelizable batches:

1. Parse all `- [ ]` lines with task IDs
2. Identify `[P]` markers (parallelizable)
3. Group consecutive `[P]` tasks that modify different files into batches
4. Non-`[P]` tasks form single-task batches

> **Reference:** See [parallel-detection.md](parallel-detection.md) for detection algorithm.

## Subagent Dispatch Template

**For single-task batch:**

```
Task tool (general-purpose):
  description: "Implement Task N: [task name]"
  prompt: |
    You are implementing Task N from [plan-file].

    Read that task carefully. Your job is to:
    1. Implement exactly what the task specifies
    2. Write tests (following TDD if task says to)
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
[Single message - launch simultaneously]
Task tool (general-purpose):
  description: "Implement Task N1: [task name]"
  prompt: [same template as above]

Task tool (general-purpose):
  description: "Implement Task N2: [task name]"
  prompt: [same template as above]

Task tool (general-purpose):
  description: "Implement Task N3: [task name]"
  prompt: [same template as above]
```

Wait for ALL subagents to complete before proceeding to review.

## Code Review Between Batches

After each batch completes, dispatch code reviewer for all changes:

```
Task tool (code-reviewer or general-purpose):
  description: "Review Task N implementation"
  prompt: |
    Review the changes made for Task N.

    WHAT_WAS_IMPLEMENTED: [from subagent's report]
    PLAN_OR_REQUIREMENTS: Task N from [plan-file]
    BASE_SHA: [commit before task]
    HEAD_SHA: [current commit]

    Review against:
    1. Task requirements met?
    2. Tests cover the implementation?
    3. Code quality acceptable?
    4. Any regressions?

    Return: Strengths, Issues (Critical/Important/Minor), Assessment
```

## Issue Severity Levels

| Severity | Definition | Action |
|----------|------------|--------|
| Critical | Blocks progress, breaks build/tests | Fix immediately |
| Important | Affects quality, missing coverage | Fix before next task |
| Minor | Style, naming, small improvements | Note for later |

## Fix Subagent Template

When issues need fixing:

```
Task tool (general-purpose):
  description: "Fix issues from Task N review"
  prompt: |
    Fix these issues from code review:

    [List specific issues]

    Make targeted fixes only. Don't refactor beyond what's needed.
    Run tests to verify fixes.
    Report: What you fixed, test results
```

## Workflow Diagram (DAG-Aware)

```
Load Plan
    |
    v
Parse Task DAG → Build Batches
    |
    v
[For each batch]
    |
    +--> Single task batch?
    |         |
    |    YES: Dispatch ONE implementation subagent
    |         |
    |    NO (parallel [P] tasks):
    |         Dispatch ALL subagents simultaneously
    |         (single message, multiple Task tool calls)
    |         |
    |         v
    +--> Wait for ALL subagents in batch
    |         |
    |         v
    +--> Review ALL changes from batch
    |         |
    |         v
    |    Issues Found? --YES--> Dispatch Fix Subagent(s)
    |         |                      |
    |         NO                     |
    |         |                      v
    |         v               Verify Fixes
    |    Mark Batch Complete <-------+
    |         |
    v         v
[Next Batch or Final Review]
```

## Best Practices

1. **Parallel when safe** - Dispatch `[P]` tasks simultaneously if they modify different files
2. **Never parallel on same file** - File conflicts make merging impossible
3. **Fresh context** - Each subagent starts clean, no pollution from previous work
4. **Review every batch** - Don't skip reviews, issues compound
5. **Fix before proceeding** - Critical issues block, Important issues fix first
6. **Track with TodoWrite** - Maintain visibility into progress
