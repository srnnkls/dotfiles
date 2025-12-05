# Global Development Guide

## Type-Driven Compositional Programming

*Philosophy*: Domain-first modeling is the baseline, not over-engineering. Even small scripts benefit from explicit types over untyped containers. The overhead is minimal; the benefits (type safety, refactorability) compound over time.

*DDD Through Types*: Apply Domain-Driven Design pragmatically:
- *Value Objects*: Immutable data structures with validation
- *Ubiquitous Language*: Named types create shared vocabulary
- *Bounded Contexts*: Feature-based modules
- *Rich Domain Models*: Behavior on types + composed functions
- *Invariants*: Parse-don't-validate with type constraints

Start with types (your domain vocabulary), grow behavior as needed. Types ARE the design.

## Workflow

1. *Before making changes*: Run type checker to ensure clean starting state
2. *While coding*: Fix type errors incrementally, don't accumulate them
3. *After changes*:
   - Format code
   - Type check
   - Run relevant tests (prefer single tests over full suite for speed)
4. *Before committing*: Ensure type checker passes with no errors
5. *Commits*: Write clear commit messages following the existing style
6. *Pull requests*: Only when explicitly requested

## Core Architectural Rules (MUST FOLLOW)

1. **No behavioral inheritance** - Only use inheritance for exceptions/errors. Use composition and interfaces/protocols.
2. **Parse-don't-validate** - Validate at system boundaries, use validated types internally.
3. **Type-driven development** - Make illegal states unrepresentable. Use discriminated unions.
4. **Composition-first architecture** - Interfaces for contracts (default), abstract base only when runtime enforcement needed.
5. **Pattern matching for control flow** - Use pattern matching for structural inspection where available.
6. **Immutable by default** - Immutable data structures for value objects. Encapsulate mutation explicitly.
7. **Radical explicitness** - No hidden behavior. Dependencies visible at call site.
8. **Trustful delegation** - Validate YOUR invariants, not theirs. Don't duplicate validation across boundaries.
9. **Exceptions by default** - Result/Either types only for: (a) async task coordination, (b) batching validation errors.
10. **Pragmatic separation** - Keep simple logic on types. Extract when complex, shared, or pulls in dependencies.

## Avoid Focus Leakage

Don't let your internal thought process leak into artifacts. Keep your reasoning, plans, and TODO notes in your head or task list - not in code comments, documents, or plans you create.

This is especially important for AI assistants: we have a natural tendency to narrate reasoning, explain choices, and leave breadcrumbs of our thought process. That's helpful in conversation, but it pollutes artifacts. Someone reading a plan six months later doesn't need "I considered X but chose Y because..." - they just need Y.

**Signs of focus leakage:**
- Comments explaining your thought process rather than the code's purpose
- TODO notes that belong in a task tracker
- Documents that narrate your journey instead of conveying information
- Plans that include your uncertainties rather than clear decisions

When creating any artifact, ask: "Is this about the thing itself, or about my process of creating it?"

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

## Project Structure

- *Feature-based organization*: Group by feature/domain, not by technical layer
- *Module cohesion*: Keep related types + functions together (split at ~500 lines)
- *Public APIs*: Explicit exports in module entry points

## Common Mistakes to Avoid

- Using inheritance for code reuse (use composition)
- Classes as namespaces (use modules - most languages have a namespace mechanism)
- Polluting domain with mixins (extract to adapter/renderer classes)
- Missing timeouts on async I/O
- Comments that restate code or compensate for bad names
- Section divider comments (`# ====`, `// ----`) instead of splitting into modules
