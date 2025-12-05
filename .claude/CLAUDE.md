# General

## Avoid Focus Leakage

Don't let your internal thought process leak into artifacts. Keep your reasoning, plans, and TODO notes in your head or task list - not in code comments, documents, or plans you create.

This is especially important for AI assistants: we have a natural tendency to narrate reasoning, explain choices, and leave breadcrumbs of our thought process. That's helpful in conversation, but it pollutes artifacts. Someone reading a plan six months later doesn't need "I considered X but chose Y because..." - they just need Y.

**Signs of focus leakage:**
- Comments explaining your thought process rather than the code's purpose
- TODO notes that belong in a task tracker
- Documents that narrate your journey instead of conveying information
- Plans that include your uncertainties rather than clear decisions

When creating any artifact, ask: "Is this about the thing itself, or about my process of creating it?"

# Workflow

## The Cycle: Design → Plan → Delegate → Review → Repeat

1. **Design** (`plan-brainstorm` skill) - Interactive Socratic refinement through questioning and incremental validation
2. **Plan** (`plan-create` skill) - Create plan.md, context.md, tasks.md in `./plans/current/[task-name]/`
3. **Delegate** (`task-dispatch` skill) - Fresh subagent per task with quality gates between tasks
4. **Review** (`code-review` skill) - Review completed work before continuing
5. **Repeat** - Update plan (`plan-update`), continue cycle, archive when done (`plan-archive`)

## Task Execution

Subagent roles in `task-dispatch`:
- **Implementer** - Writes code following TDD (red-green-refactor)
- **Tester** - Verifies completeness
- **Reviewer** - Provides actionable feedback

Each task gets a fresh subagent to prevent context pollution.

## Test-Driven Development

Use `code-test` skill for TDD workflow:
- **RED**: Write failing test first
- **GREEN**: Minimal code to pass
- **REFACTOR**: Clean up while green

## Code Quality

- `code-write` skill - Language-specific patterns and guidelines
- `code-debug` skill - Root cause tracing before fixing

## Comments & Documentation

**The 5x Rule:** Spend 5x more time finding good names than writing comments.

**Write comments for:**
- WHY (business rules, workarounds, non-obvious decisions)
- Critical invariants that can't be encoded in types

**Don't write comments for:**
- WHAT the code does (the code already says this)
- HOW it works (should be obvious from good names)
- Restating the obvious (type hints + names make it clear)
- Structuring sections (`# ====`) - split into modules instead

When you feel the urge to add a comment, ask yourself: "Can I make this code so clear through naming that the comment becomes unnecessary?"
