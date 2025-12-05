---
name: code-write
description: Language-specific coding guidelines. Use when writing code in Python or other supported languages.
---

# Code Write Skill

Language-specific patterns, anti-patterns, and best practices for writing code.

---

## When to Use

- Writing code in supported languages
- Deciding on code structure, patterns, or style
- Designing domain models or data structures
- Organizing code into modules

---

## Supported Languages

### Python

Comprehensive Python guidelines covering:

| Resource | When to Use |
|----------|-------------|
| [async-io.md](resources/python/async-io.md) | Async/await, TaskGroups, timeouts, blocking I/O |
| [composition.md](resources/python/composition.md) | Classes vs functions, protocols, inheritance |
| [control-flow.md](resources/python/control-flow.md) | Pattern matching, iteration vs recursion |
| [domain-types.md](resources/python/domain-types.md) | Dataclasses, Pydantic, discriminated unions |
| [errors.md](resources/python/errors.md) | Exceptions vs Result types, error propagation |
| [modules.md](resources/python/modules.md) | Package structure, imports, public APIs |
| [quality.md](resources/python/quality.md) | Naming, comments, docstrings, anti-patterns |

---

## Quick Reference: Python Anti-Patterns

Flag these when writing or reviewing Python code:

- Behavioral inheritance (except exceptions)
- `@staticmethod` (use module functions)
- `dict[str, Any]` deep in logic (parse at boundaries)
- Global mutable state
- Positional pattern matching (use keyword patterns)
- Blocking I/O in async context
- Missing timeouts on async I/O
- Mutable default arguments
- Section divider comments (split into modules)

---

## Related Skills

- **code-review**: Review methodology (delegates here for language specifics)
- **pr-review**: GitHub PR workflow (delegates to code-review)

---

## Reference

- [defense-in-depth.md](reference/defense-in-depth.md) - Multi-layer validation patterns
- [root-cause-tracing.md](reference/root-cause-tracing.md) - Tracing bugs to their source
