# Subagent Workflow Details

## Subagent Dispatch Template

When dispatching a task implementation subagent:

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

## Code Review Between Tasks

After each task, dispatch code reviewer:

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

## Workflow Diagram

```
Load Plan
    |
    v
[For each task]
    |
    +--> Dispatch Implementation Subagent
    |         |
    |         v
    |    Subagent Reports
    |         |
    |         v
    +--> Review Changes
    |         |
    |         v
    |    Issues Found? --YES--> Dispatch Fix Subagent
    |         |                      |
    |         NO                     |
    |         |                      v
    |         v               Verify Fix
    |    Mark Complete <-----------+
    |         |
    v         v
[Next Task or Final Review]
```

## Best Practices

1. **One task at a time** - Don't dispatch parallel implementation subagents (conflicts)
2. **Fresh context** - Each subagent starts clean, no pollution from previous work
3. **Review every task** - Don't skip reviews, issues compound
4. **Fix before proceeding** - Critical issues block, Important issues fix first
5. **Track with TodoWrite** - Maintain visibility into progress
