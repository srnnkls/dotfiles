---
description: Review code using generic review methodology
---

## User Input

```text
$ARGUMENTS
```

## Task

Use the `code-review` skill to review code changes.

**Target:** `$ARGUMENTS` (file path, directory, or description of what to review)

Follow the code-review skill workflow to:
1. Understand context and requirements
2. Detect language and load guidelines from `code-write`
3. Review by category (correctness, style, performance, security)
4. Categorize issues by severity (critical, high, medium)
5. Provide actionable feedback

> **See**: `.claude/skills/code-review/SKILL.md` for methodology.
