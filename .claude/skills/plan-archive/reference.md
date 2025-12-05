# Plan Archive Best Practices

## Archive Organization

1. **One archive per completed plan** - Don't combine multiple plans
2. **Preserve directory structure** - Keep all three files together
3. **Update immediately when done** - Don't let completed plans linger in current/
4. **Write good summaries** - Future you will thank present you
5. **Document the why** - Especially for abandoned/incomplete plans
6. **Keep git history** - Don't delete branches until merged and verified

## After Archiving

The `./plans/current/` directory should be empty (or contain only active plans).

If starting new work immediately, use `/plan.create` to set up new documents.

## Troubleshooting

**Q: What if the user didn't provide a plan name?**
A: List available plans in `./plans/current/` and ask: "Which plan should I archive? Usage: `/plan.archive <plan-name>`"

**Q: What if no ./plans/current/ directory exists?**
A: Nothing to archive. Inform user: "No current plans found at ./plans/current/"

**Q: What if the plan has no associated branch?**
A: Skip Git Operations step. Document as "Branch: N/A" in archive index.

**Q: What if multiple people worked on this plan?**
A: In Archive Notes, add "### Contributors" section listing who worked on what.

**Q: Should I archive if tests are failing?**
A: Only with explicit user confirmation. Mark status as "Incomplete - Failing Tests".

**Q: How long to keep archives?**
A: Indefinitely. They're documentation. If they become too large, consider moving older ones to a separate archive-old/ directory, but keep README.md entries.

## Example Archive Notes

```markdown
---

## Archive Notes

**Archived**: 2025-11-07
**Final Status**: Complete

### Summary
Successfully implemented temporal join support with time-based relationship decorators. All type safety maintained with Ibis integration.

### Key Outcomes
- `TemporalJoin` type added to DSL with proper validation
- `@relationship(temporal=True)` decorator supports time columns
- Compilation to Ibis temporal joins working with all backends
- Full test coverage including edge cases

### Technical Debt / Future Work
- Consider adding support for time range joins (not just equality)
- Window-based temporal joins could be added later
- Performance optimization for large temporal datasets

### Lessons Learned
- Ibis expression validation at construction time prevented many runtime errors
- Pattern matching with keyword patterns made IR traversal much cleaner
- Early prototyping with real data exposed edge cases that unit tests missed
```
