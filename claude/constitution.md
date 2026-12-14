# Dotfiles Constitution

## Core Principles

### I. Spec-First Development

Specifications drive implementation, not the reverse. Every non-trivial change begins with a spec that defines scope, behavior, and acceptance criteria. Implementation without specification is speculative coding.

### II. Test-Driven Development (NON-NEGOTIABLE)

TDD mandatory for all code implementations. Red-Green-Refactor cycle strictly enforced:
- Write failing test first
- Write minimal code to pass
- Refactor while green

No production code without a failing test. No exceptions.

### III. Skill Modularity

Each skill is self-contained with clear boundaries:
- Single responsibility per skill
- Explicit dependencies declared
- No implicit coupling between skills
- Skills compose through documented interfaces

### IV. YAML-First Configuration

Structured data over markdown for machine-readable artifacts:
- Configuration in YAML for parsing and validation
- Markdown for human documentation only
- Frontmatter metadata in structured format
- Hooks and policies as declarative YAML

### V. Simplicity

Minimal complexity, YAGNI. Start with the simplest solution that could work:
- No premature abstraction
- No speculative features
- Delete code that isn't earning its keep
- Complexity must be justified

## Quality Gates

All changes must pass:
- Relevant test suite (unit, integration)
- Linting and formatting checks
- Manual verification of changed behavior

Verification before completion claims. Evidence before assertions.

## Governance

This constitution supersedes conflicting practices. Amendments require:
1. Clear rationale documenting the problem
2. Proposed change with impact assessment
3. Update to version and last amended date

All implementation work must verify compliance with these principles. Use CLAUDE.md for runtime development guidance.

**Version**: 1.0.0 | **Ratified**: 2025-12-17 | **Last Amended**: 2025-12-17
