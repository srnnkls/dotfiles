# Review Summary Template

Use this structure for PR review summaries:

```markdown
## Review Summary

*Style Reference:* [Style Guide](link) (repo#pr)

---

### Context: Requirements from #{issue}

[Brief description of expected pattern/architecture from related issues]

---

### Critical Deviation: [Main Issue]

| Aspect | Expected | Actual |
|--------|----------|--------|
| [aspect] | [expected] | [actual] |

---

### Issues Summary

**Critical (blocking):**
- [Issue description]

**High priority:**
- [Issue description]

**Medium priority:**
- [Issue description]

---

### Recommended Changes

1. [Concrete recommendation with code example]
```

## Section Guidelines

**Style Reference**: Link to relevant style guide with repo/PR reference.

**Context**: Reference related issues that define requirements or patterns.

**Critical Deviation**: Use table format to compare expected vs actual for major issues.

**Issues Summary**: Categorize by severity:
- *Critical*: Blocks merge, fundamental problems
- *High*: Should fix before merge
- *Medium*: Nice to fix, not blocking

**Recommended Changes**: Numbered list with concrete code examples.
