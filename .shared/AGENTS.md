# General


## IMPORTANT: Avoid Focus Leakage

Keep all internal reasoning out of artifacts. Types of focus leakage:
- **Justifications** — "using X because Y", "I chose this approach since..."
- **Process narration** — "first we do X, then Y", "let me explain..."
- **Defensive explanations** — preempting questions nobody asked
- **Uncertainty markers** — "this might need...", "consider whether..."
- **TODO/FIXME notes** — use task tracker, not code comments
- **Educational commentary** — explaining what self-evident code does

**The test:** Is this about the artifact, or about my process of creating it?

## Bash Commands

Always consult `/bash-use` skill before executing bash commands. It provides safety guidelines, patterns, and constraints that prevent dangerous operations.

## MANDATORY: File Deletion

Never use `rm`. Use `trash` for all interactive file removal. Recoverable via OS trash; git-tracked files remain restorable via `git checkout`.

## MANDATORY: Codebase Orientation with gestalt

Run `gestalt map` and/or `gestalt analyze` before working in any repository. This applies to:

- **Explore subagents** — Run `gestalt map` as the first action when delegated exploration tasks
- **Plan mode** — Run `gestalt map` (navigation) or `gestalt analyze` (architecture) before designing an implementation plan
- **All subagents** (implementers, testers, reviewers) — Run `gestalt map` to orient before starting work
- **New repo or unfamiliar area** — Always `gestalt map` first, drill into specifics with `callers`/`callees`/`refs`

```bash
gestalt map                             # Where do I look?
gestalt analyze                         # What are the hotspots, seams, coupling?
gestalt callers <symbol>                # Who calls this?
gestalt callees <symbol>                # What does this call?
gestalt refs <symbol>                   # All references
```

Start with gestalt for structural understanding (call graphs, clusters, hotspots), then use Glob/Grep for targeted lookups — use both.

# Workflow

## The Cycle: Scope → Delegate → Review → Repeat

1. **Scope** (`/scope`) - Research, validate requirements, create tracking documents
2. **Delegate** (`task-dispatch` skill) - Fresh subagent per task with quality gates
3. **Review** (`/review` skill) - Review completed work before continuing
4. **Repeat** - Update scope (`/scope update`), continue cycle, mark done (`/scope done`)

## Scope Pipeline

```
/scope [name]                 # auto-detect: create, resume, or operate
/scope review [name]          # multi-agent review
/scope update [name]          # sync task status from git
/scope done [name]            # mark complete
/scope list                   # show active scopes
```

**Issue type selection (first question):**
- Initiative (months) → 5 questions, full taxonomy
- Feature (weeks) → 5 questions, full taxonomy
- Task (days) → 3 questions, minimal taxonomy
- Exploratory → classify first, then restart

**Validation loop:** Prioritized clarifications using multiSelect, tracked by taxonomy (Scope, Behavior, Data Model, Constraints, Edge Cases, Integration, Terminology).

**Output:** scope.md, tasks.yaml, dependencies.yaml, validation.yaml (+ optional design.md)

## MANDATORY: Task Execution

Always use TDD workflow for implementation tasks.

When implementing features or fixing bugs:
1. Use `code-test` skill FIRST to write failing tests (RED)
2. Write minimal code to pass tests (GREEN)
3. Refactor while staying green
4. Never write implementation code before tests

Subagent roles in `task-dispatch`:
- **Implementer** - Writes code following TDD (red-green-refactor)
- **Tester** - Verifies completeness
- **Reviewer** - Provides actionable feedback

Each task gets a fresh subagent to prevent context pollution. Every subagent must run `gestalt map` as its first action to orient (see **Codebase Orientation with gestalt**).

**When to use what:**
- Single implementation task → Use `code-test` skill directly
- Multiple independent tasks → Use `task-dispatch` to parallelize
- Large feature → Use `/scope`, then `task-dispatch`

## Test-Driven Development

Use `code-test` skill for TDD workflow:
- **RED**: Write failing test first
- **GREEN**: Minimal code to pass
- **REFACTOR**: Clean up while green

## Code Quality

- `/loqui` skill - Language-specific coding guidelines, patterns, and best practices. **Always consult `/loqui` first** when implementing code.
- `code-debug` skill - Root cause tracing before fixing

## Comments & Documentation

**IMPORTANT — The 5x Rule:** Spend 5x more time finding good names than writing comments. Only comment WHY (business rules, workarounds, non-obvious decisions), never WHAT or HOW.
