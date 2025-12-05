---
description: Apply language-specific coding guidelines when writing code
---

## User Input

```text
$ARGUMENTS
```

## Task

Use the `code-write` skill to apply language-specific coding guidelines.

**Context:** `$ARGUMENTS` (language, task description, or code to write)

Load appropriate language resources:
- **Python**: `code-write/resources/python/*`
  - async-io, composition, control-flow, domain-types, errors, modules, quality

Apply patterns and avoid anti-patterns from the guidelines.

> **See**: `.claude/skills/code-write/SKILL.md` for available resources.
