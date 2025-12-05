---
description: Review a GitHub PR with inline comments
---

## User Input

```text
$ARGUMENTS
```

## Task

Use the `pr-review` skill to review the specified pull request.

**PR reference:** `$ARGUMENTS` (format: `owner/repo#N` or just `#N` with repo context)

Follow the pr-review skill workflow to:
1. Configure review (focus, severity, scope)
2. Fetch PR context and diff
3. Load review methodology from `code-review`
4. Load language guidelines from `code-write`
5. Generate YAML review artifact
6. Push to GitHub

> **See**: `.claude/skills/pr-review/SKILL.md` for complete workflow.
