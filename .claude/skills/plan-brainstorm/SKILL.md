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

### Step 1: Gather Context

1. Examine relevant files, docs, recent commits
2. Understand existing patterns and constraints

### Step 2: Interactive Questioning

**ALWAYS use AskUserQuestion tool** for structured dialogue:

**Question 1: Core Purpose**
```
What is the primary goal of this feature?
- Option A: [inferred goal 1]
- Option B: [inferred goal 2]
- Option C: [inferred goal 3]
```

**Question 2: Constraints**
```
What constraints should guide the design?
- Performance critical
- Must integrate with existing [X]
- Minimal changes preferred
- Future extensibility important
```

**Question 3: Success Criteria**
```
How will we know this is complete?
- [specific criterion 1]
- [specific criterion 2]
- [specific criterion 3]
```

Continue with follow-up questions as needed. **One question at a time.**

### Step 3: Propose Approaches

Use **AskUserQuestion** to present options:

```
Which approach should we take?
- Approach A: [brief description] - Trade-off: [X]
- Approach B: [brief description] - Trade-off: [Y]
- Approach C: [brief description] - Trade-off: [Z]
```

Lead with your recommendation and explain why.

**Apply YAGNI ruthlessly** - question every "nice to have".

### Step 4: Incremental Design Presentation

Present design in small sections (200-300 words each).

After each section, use **AskUserQuestion**:
```
Does this section look right?
- Yes, continue
- Needs clarification on [specific point]
- Go back and revise
```

Cover: Architecture → Data flow → Error handling → Testing approach

### Step 5: Confirm and Transition

```
Ready to proceed?
- Yes, create implementation plan
- Need more refinement
- Park this for now
```

---

## Key Principles

| Principle | Why |
|-----------|-----|
| **AskUserQuestion always** | Structured interaction, not walls of text |
| One question at a time | Don't overwhelm |
| Multiple choice preferred | Easier to answer, faster iteration |
| YAGNI ruthlessly | Remove unnecessary features |
| Explore alternatives | Always 2-3 approaches before settling |
| Incremental validation | Present in sections, validate each |

---

## After the Design

**If continuing to implementation:**
1. Ask: "Ready to set up for implementation?"
2. Consider using `git-worktree-use` for isolated workspace
3. Create detailed implementation plan
4. Use `task-dispatch` for execution

---

## Red Flags

- **Not using AskUserQuestion** - walls of text instead of structured dialogue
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
