---
name: plan-brainstorm
description: Socratic design refinement before coding. Use when creating or developing features - refines rough ideas into fully-formed designs through collaborative questioning and incremental validation.
---

# Brainstorming Ideas Into Designs

Help turn ideas into fully formed designs through natural collaborative dialogue.

**Core principle:** Understand before building. Question before assuming. Validate incrementally.

---

## When to Use

**Use for:**
- New features before implementation
- Unclear requirements that need refinement
- Complex changes needing design exploration
- When multiple approaches seem viable

**Don't use for:**
- Clear mechanical tasks
- Simple bug fixes
- Well-specified changes

---

## The Process

### Understanding the Idea

1. **Check Project Context First**
   - Examine relevant files, docs, recent commits
   - Understand existing patterns and constraints

2. **Ask Questions One at a Time**
   - Prefer multiple choice when possible
   - Only one question per message
   - Focus on: purpose, constraints, success criteria

3. **Break Complex Topics into Multiple Questions**
   - If a topic needs more exploration, ask follow-ups
   - Don't overwhelm with multiple questions at once

### Exploring Approaches

1. **Propose 2-3 Different Approaches**
   - Each with clear trade-offs
   - Present conversationally with reasoning

2. **Lead with Your Recommendation**
   - Explain why you recommend it
   - Be clear about alternatives and their trade-offs

3. **Apply YAGNI Ruthlessly**
   - Remove unnecessary features from all designs
   - Question every "nice to have"

### Presenting the Design

1. **Present in Small Sections**
   - 200-300 words per section
   - Ask after each: "Does this look right so far?"

2. **Cover Key Areas**
   - Architecture and components
   - Data flow
   - Error handling
   - Testing approach

3. **Be Ready to Go Back**
   - Clarify if something doesn't make sense
   - Revise based on feedback

---

## Key Principles

| Principle | Why |
|-----------|-----|
| One question at a time | Don't overwhelm |
| Multiple choice preferred | Easier to answer |
| YAGNI ruthlessly | Remove unnecessary features |
| Explore alternatives | Always 2-3 approaches before settling |
| Incremental validation | Present in sections, validate each |
| Be flexible | Go back and clarify when needed |

---

## After the Design

**If continuing to implementation:**
1. Ask: "Ready to set up for implementation?"
2. Consider using `git-worktree-use` for isolated workspace
3. Create detailed implementation plan
4. Use `task-dispatch` for execution

---

## Red Flags

- Jumping to implementation without design
- Asking multiple questions at once
- Presenting huge design documents without checkpoints
- Not exploring alternatives
- Adding features "just in case"

---

## Integration

**Use with:**
- `git-worktree-use` - Set up isolated workspace after design approval
- `task-dispatch` - Execute implementation plan
- `code-test` - TDD during implementation
