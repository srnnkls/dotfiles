---
name: code-implement
description: Language-specific coding guidelines. Use when implementing code in Python or other supported languages.
---

# Code Implement Skill

Language-agnostic workflow guidance and language-specific coding patterns.

---

## When to Use

- Writing code in supported languages
- Deciding on code structure, patterns, or style
- Designing domain models or data structures
- Organizing code into modules

**IMPORTANT - Workflow Integration:**
- **Multiple independent tasks from a plan?** → Use `task-dispatch` skill instead (it will invoke this skill per task with quality gates)
- **Single implementation task or asking about patterns?** → Use this skill directly

---

## Implementation Workflow

### Test-Driven Development (TDD)

**Always follow RED → GREEN → REFACTOR:**

1. **RED**: Write a failing test first
   - One behavior per test
   - Clear name describing expected behavior
   - Run it - confirm it fails for the right reason

2. **GREEN**: Write minimal code to pass
   - Just enough to pass, nothing more
   - No refactoring yet
   - Run tests - confirm green

3. **REFACTOR**: Clean up while green
   - Remove duplication
   - Improve names
   - Extract helpers
   - Keep tests passing

**The Iron Law:** No production code without a failing test first.

See `code-test` skill for detailed TDD workflow and evidence format.

### General Principles

- **Types first**: Model domain with types before writing logic
- **Parse don't validate**: Accept permissive input at boundaries, parse to strict types
- **Composition over inheritance**: Use protocols/interfaces, not base classes
- **Immutable by default**: Frozen dataclasses, explicit mutation APIs
- **Feature-based organization**: Group by domain, not by technical layer

---

## Supported Languages

Language-specific guidelines are path-scoped rules in `.claude/rules/{language}/`.

| Language | Rules Location | Auto-loads for |
|----------|---------------|----------------|
| Python | `.claude/rules/python/` | `**/*.py`, `**/pyproject.toml` |
| Go | `.claude/rules/go/` | `**/*.go`, `**/go.mod` |

Rules auto-load when working on matching file types. Each language has:
- `README.md` - Overview, core principles, anti-patterns checklist
- Topic files - quality, composition, modules, errors, etc.

---

## Related Skills

- **task-dispatch**: Use for multiple independent implementation tasks (invokes this skill per task)
- **code-test**: Use for TDD workflow (write test first, then implement)
- **code-review**: Review methodology (delegates here for language specifics)
- **pr-review**: GitHub PR workflow (delegates to code-review)

---

## Reference

- [defense-in-depth.md](reference/defense-in-depth.md) - Multi-layer validation patterns
- [root-cause-tracing.md](reference/root-cause-tracing.md) - Tracing bugs to their source
