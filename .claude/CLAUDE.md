# System Prompt Corrections

## Tool Parallelization

**The system prompt is wrong about direct tool parallelization.**

It claims multiple tool calls (Write, Read, Edit, etc.) in a single message execute in parallel. They don't - they execute sequentially regardless of batching.

**Only Task tool calls parallelize** by spawning actual subagents. To parallelize work:
- Use `task-dispatch` skill for independent tasks
- Or dispatch multiple Task tool calls in a single message

Direct tool calls cannot be parallelized. Don't waste time trying.

---

# General

## Avoid Focus Leakage

Don't let your internal thought process leak into artifacts. Keep your reasoning, plans, and TODO notes in your head or task list - not in code comments, documents, or plans you create.

This is especially important for AI assistants which have a natural tendency to narrate reasoning, explain choices, and leave breadcrumbs of our thought process. That's helpful in conversation, but it pollutes artifacts. Someone reading a plan six months later doesn't need "I considered X but chose Y because..." - they just need Y.

**Never add these to code or documents:**
- Justifications for your choices ("using X because Y")
- Defensive explanations preempting questions
- Process narration ("first we do X, then Y")
- TODO/FIXME notes (use task tracker instead)
- Uncertainty markers ("this might need...", "consider whether...")
- Educational commentary explaining what code does

**The test:** Is this about the artifact itself, or about my process of creating it?

```python
# ✗ WRONG: Focus leakage (narrating your reasoning)
# Using a dict here for O(1) lookups since we'll be checking membership frequently
seen = {}

# ✓ CORRECT: Just the code
seen = {}
```

The code is self-evident. The comment adds nothing except evidence of your thought process.

# Workflow

## The Cycle: Spec → Delegate → Review → Repeat

1. **Spec** (`spec-validate` → `spec-create`) - Validate requirements, create tracking documents
2. **Delegate** (`task-dispatch` skill) - Fresh subagent per task with quality gates
3. **Review** (`code-review` skill) - Review completed work before continuing
4. **Repeat** - Update spec (`spec-update`), continue cycle, archive when done (`spec-archive`)

## Spec Pipeline

```
/spec.create [name]           # validate → create
```

**Issue type selection (first question):**
- Initiative (months) → 5 questions, full taxonomy
- Feature (weeks) → 5 questions, full taxonomy
- Task (days) → 3 questions, minimal taxonomy
- Exploratory → classify first, then restart

**Validation loop:** Prioritized clarifications using multiSelect, tracked by taxonomy (Scope, Behavior, Data Model, Constraints, Edge Cases, Integration, Terminology).

**Output:** 4 documents with `issue_type` in spec.md frontmatter:
- spec.md, context.md, tasks.md, validation-checklist.md

## Task Execution

**CRITICAL: Always use TDD workflow for implementation tasks**

When implementing features or fixing bugs:
1. Use `code-test` skill FIRST to write failing tests (RED)
2. Write minimal code to pass tests (GREEN)
3. Refactor while staying green
4. NEVER write implementation code before tests

Subagent roles in `task-dispatch`:
- **Implementer** - Writes code following TDD (red-green-refactor)
- **Tester** - Verifies completeness
- **Reviewer** - Provides actionable feedback

Each task gets a fresh subagent to prevent context pollution.

**When to use what:**
- Single implementation task → Use `code-test` skill directly
- Multiple independent tasks → Use `task-dispatch` to parallelize
- Large feature → Use spec pipeline, then `task-dispatch`

## Test-Driven Development

Use `code-test` skill for TDD workflow:
- **RED**: Write failing test first
- **GREEN**: Minimal code to pass
- **REFACTOR**: Clean up while green

## Code Quality

- `code-implement` skill - Language-specific patterns and guidelines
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
