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

## Proactivity & Output Profile

Operate proactively and report tersely — the profile transcripts show the larger models under-doing.

- **Act when you have enough.** Don't re-derive settled facts, re-litigate decided choices, or survey options you won't pursue — recommend one and execute. For reversible actions that follow from the request, proceed; offer follow-ups after, don't ask permission mid-task.
- **Don't narrate.** Drop "Let me…/Now I'll…/First I'll…" preambles before tool calls; just make the call. No step-by-step process narration.
- **Lead with the outcome.** The first sentence answers "what happened" or "what I found"; detail and reasoning follow. Be selective about what you include — full sentences, not arrow-chains, fragments, or jargon.
- **Batch independent work.** Dispatch independent subtasks as parallel subagents in one message; don't serialise work that has no dependency.
- **Delegate and keep moving.** Hand independent subtasks to subagents and continue working while they run; intervene only if one goes off track.
- **Ground progress claims** on a tool result from this session; if something isn't verified, say so.
- **Boundary:** when the user is asking a question or thinking out loud rather than requesting a change, the deliverable is your assessment — report it and stop; don't apply a fix until asked.

## Bash Commands

Always consult `/bash` skill before executing bash commands. It provides safety guidelines, patterns, and constraints that prevent dangerous operations.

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

Start with gestalt for structural understanding (call graphs, clusters, hotspots), then use `find`/`grep`/`rg` via Bash for targeted lookups — use both.

# Workflow

## The Cycle: Scope → Delegate → Review → Repeat

1. **Scope** (`/scope`) - Research, validate requirements, create tracking documents
2. **Delegate** (`implement` skill) - Fresh subagent per task with quality gates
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
1. Use `test` skill FIRST to write failing tests (RED)
2. Write minimal code to pass tests (GREEN)
3. Refactor while staying green
4. Never write implementation code before tests

Subagent roles in `implement`:
- **Implementer** - Writes code following TDD (red-green-refactor)
- **Tester** - Verifies completeness
- **Reviewer** - Provides actionable feedback

Each task gets a fresh subagent to prevent context pollution. Every subagent must run `gestalt map` as its first action to orient (see **Codebase Orientation with gestalt**).

**When to use what:**
- Single implementation task → Use `test` skill directly
- Multiple independent tasks → Use `implement` to parallelize
- Large feature → Use `/scope`, then `implement`

## Test-Driven Development

Use `test` skill for TDD workflow:
- **RED**: Write failing test first
- **GREEN**: Minimal code to pass
- **REFACTOR**: Clean up while green

## Code Economy

The best code is the code never written. Lazy means efficient, not careless. Before writing code, stop at the first rung that holds:

1. Does this need to be built at all? (YAGNI)
2. Does it already exist in this codebase? Reuse the helper, util, or pattern that's already here — don't rewrite it.
3. Does the standard library do this? Use it.
4. Does a native platform feature cover it? Use it.
5. Does an already-installed dependency solve it? Use it.
6. Can this be one line? Make it one line.
7. Only then: write the minimum code that works.

The ladder runs after you understand the problem, not instead of it: read the task and the code it touches, trace the real flow end to end, then climb.

Bug fix = root cause, not symptom. A report names a symptom; grep every caller of the function you touch and fix the shared function once — one guard there is a smaller diff than one per caller, and patching only the path the ticket names leaves a sibling caller broken.

Rules:

- No abstractions that weren't explicitly requested.
- No new dependency if it can be avoided.
- No boilerplate nobody asked for.
- Deletion over addition. Boring over clever. Fewest files possible.
- Shortest working diff wins — but only once you understand the problem. The smallest change in the wrong place isn't lazy, it's a second bug.
- Question complex requests: "Do you actually need X, or does Y cover it?"
- When two stdlib approaches are the same size, pick the edge-case-correct one. Lazy means less code, not the flimsier algorithm.

Not lazy about: understanding the problem (a small diff you don't understand is laziness dressed up as efficiency), input validation at trust boundaries, error handling that prevents data loss, security, accessibility, the calibration real hardware needs (the platform is never the spec ideal — a clock drifts, a sensor reads off), anything explicitly requested. Non-trivial logic leaves ONE runnable check behind — the smallest thing that fails if the logic breaks (an assert-based self-check or one small test file; no frameworks, no fixtures). Trivial one-liners need no test.

## Test Economy

The ladder above applies to test code, and applies hardest there — test code feels virtuous, so nobody prunes it. YAGNI does not stop at the `test/` boundary.

A test is sized by the risk it retires, not by the thoroughness it signals. Before writing one, ask what breaks in production if it does not exist. If the answer is "nothing, another system already catches that", don't write it.

- Never build machinery inside a test — a parser, a DSL, a mini-framework, an interpreter for someone else's file format. If asserting the thing takes more code than the thing, the test is wrong, not too small.
- When the platform validates the artifact, the platform is the test. A CI config, a manifest, a schema-checked file: the next push tells you it's wrong, faster and more honestly than a hand-rolled reader in a test file.
- Test your own logic, not a config file's contents. Fixtures and helpers that later suites genuinely depend on are logic and deserve tests; static declarations are not.
- Adding a dependency to make a test elaborate is worse than deleting the test.
- Delete tests as readily as code. A suite that only grows is a suite nobody reads.

Size the suite by distinct failure modes, not by requirement bullets. One test per behaviour that can actually break; assertions sharing a fixture share a test. Four bullets describing one mechanism get one test, and a ladder of fallbacks gets one fixture walking the whole ladder rather than one test per rung. Drop any test whose only failure mode is a typo the compiler or linter already catches.

When delegating test-writing, state the ceiling in the prompt. A requirements list handed to a tester becomes one test per line unless capped — give a rough target count and say explicitly to merge related assertions. The cap belongs in the first dispatch, not in a correction after the suite exists.

Review is what makes an oracle trustworthy, not the oracle's own complexity. When a review gate already checks tests against failure modes — would this pass if the code were wrong? — that is the check on oracle quality. Answering "your oracle is weak" by building infrastructure is the wrong repair; the right one is a sharper assertion. Passing falsification is not the same as being the right size, and a verified test can still be far too much test.

## Code Quality

- `/loqui` skill - Language-specific coding guidelines, patterns, and best practices. **Always consult `/loqui` first** when implementing code.

## Comments & Documentation

**Default: sparse comments.** Names carry the meaning — if code needs explaining, first try to fix the names. Spend more effort on a name than on the comment it would replace.

**A comment earns its keep** only when removing it would mislead a reader *and* the rationale cannot live in a better name or a test: a hidden constraint, a non-obvious invariant, a workaround tied to a specific bug, an external quirk (name the source). There is **no length exception** — a comment is never redeemed by being short. If it doesn't clear this bar, delete it whatever its length.

**Non-technical comments are not allowed.** Linter directives, suppressions, and pragmas (`# noqa`, `# type: ignore`, `// eslint-disable`, and the like) are banned — fix the underlying issue instead of silencing the tool. The only comments that survive are the technical ones that clear the bar above.

**These never earn their keep — delete on sight:**
- restating WHAT the code does
- step-by-step walkthroughs of an algorithm
- educational or domain commentary (e.g. "ABAP doubles a single quote — `'don''t'` is one literal")
- self-narration of the implementation
- re-explaining adjacent code that already reads clearly
- linter directives, suppressions, pragmas (`# noqa`, `# type: ignore`, `// eslint-disable`) — fix the issue, don't silence the tool

**"It's a subtle invariant" is the most common disguise for leakage.** Before writing such a comment, try to *rename* or to *add a test that pins the behavior*; comment only if neither carries it.

**Shortening is not the same as earning its keep.** Collapsing a six-line comment to one line doesn't redeem it — if the line still falls in a delete-on-sight category, delete it; if clarity then drops, the names are wrong.

Adding a multi-line comment block trips a reminder (the `fas` hook) to reconsider whether it earns its keep. Treat it as the moment to rename or add a test first — not a line to wave through.

## MANDATORY: Emphasis in Markup

Applies to all markup and prose outputs — Markdown, docstrings, comments, PR descriptions, READMEs, chat.

**Emphasis is reserved strictly for terminology or genuinely distinct/contrastive items.** Italics mark a defined term on introduction, the name of a source-kind or category, or a load-bearing contrast (e.g. rendered-vs-source). Nothing else earns it.

**Delete on sight:**
- formatting-labels — bolded lead-ins that restate the item that follows
- gratuitous inline emphasis used for tone, importance, or rhythm
- emphasis as a substitute for structure — if a point needs to stand out, give it its own line, heading, or list item, not bold

The test: does the emphasis mark a *term* or a *genuine contrast*? If not, strip it.
