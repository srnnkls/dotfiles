---
name: plan-validate
description: Validation loop for planning. Clarifies requirements through structured questioning before document creation.
---

# Plan Validate Skill

Validate requirements through structured clarification. Produces validation data for plan-create.

> **Reference:** See [reference/issue-types.md](reference/issue-types.md) for type definitions and [reference/question-taxonomy.md](reference/question-taxonomy.md) for question templates.

---

## When to Use

**Use for:**
- New features before implementation
- Unclear requirements needing refinement
- Complex changes needing design exploration
- When multiple approaches seem viable

**Don't use for:**
- Clear mechanical tasks (use `plan-create --fast`)
- Simple bug fixes
- Well-specified changes

---

## Workflow

### Step 0: Check Native Plan Context

Before starting validation, check if the user has existing context from Claude's native `/plan`:

1. **Check for context:** Ask if `/plan` was used or if there's existing plan context
2. **If present:** Extract key elements:
   - Goal/objective → Seeds **Scope** taxonomy area
   - Approach/strategy → Seeds **Integration/Architecture** areas
   - Open questions → Become priority clarification targets
3. **If absent:** Proceed directly to Step 1

This step bridges native Claude planning with structured validation.

### Step 1: Issue Type Selection

**FIRST QUESTION (Always)** - Use AskUserQuestion:

```
Header: Work type
Question: What type of work is this?
multiSelect: false
Options:
- Initiative: Strategic coordination (months) - Multiple features toward business goal
- Feature: User-facing capability (weeks) - Deliverable value, multiple tasks
- Task: Implementation item (days) - Single concrete deliverable
- Exploratory: Not sure yet - Gather context first, then classify
```

This selection determines:
- **Question limit:** Tasks get 3, Features/Initiatives get 5
- **Taxonomy areas:** Tasks get minimal (3), Features/Initiatives get full (7)

**If Exploratory:** Gather context, ask 3 questions to understand scope, present classification recommendation, restart with correct type.

### Step 2: Gather Context

1. Examine relevant files, docs, recent commits
2. Understand existing patterns and constraints
3. Initialize taxonomy tracking based on issue type

**Taxonomy by type:**

| Type | Areas to Cover |
|------|----------------|
| Initiative | Scope, Behavior, Data Model, Constraints, Edge Cases, Integration, Terminology |
| Feature | Scope, Behavior, Data Model, Constraints, Edge Cases, Integration, Terminology |
| Task | Scope, Behavior, Integration |

### Step 3: Validation Loop

Ask clarifying questions in taxonomy-based batches, with re-evaluation between rounds.

**Process:**
1. Identify uncovered taxonomy areas
2. Prioritize areas by (Impact × Uncertainty)
3. Group questions by taxonomy area into batches
4. Use AskUserQuestion with multiple questions from the same area
5. Receive answers
6. Re-evaluate remaining questions for relevance (skip questions invalidated by answers)
7. Update taxonomy coverage
8. Repeat with next taxonomy area until limit reached or all Primary areas covered

**Batch format:**

```
AskUserQuestion with questions array (1-4 questions per batch):

Question 1:
  Header: [Area, max 12 chars]
  Question: [Clear question ending with ?]
  multiSelect: false
  Options: [2-4 options with implications]

Question 2:
  Header: [Same area]
  Question: [Related question]
  ...
```

**Single question format (when only one question in area):**

```
Header: [Area, max 12 chars]
Question: [Clear question ending with ?]
multiSelect: false
Options:
- Option A: [choice] - [implication]
- Option B: [choice] - [implication]
- Option C: [choice] - [implication]
- None: [default/skip]
```

**Batching rules:**
- One batch per taxonomy area (questions grouped by area)
- Multiple trigger fields within a batch combine with OR (any match)

**Batch counts:**
- Tasks: up to 3 batches (Scope, Behavior, Integration)
- Features/Initiatives: up to 7 batches (all taxonomy areas)
- Plus: additional clarification batches if "Other" answers need follow-up

**Batch size limits:**
- Tasks: up to 3 questions per batch
- Features/Initiatives: up to 4 questions per batch (AskUserQuestion max)

**Re-evaluation between batches:**
- After receiving answers, check if pending questions are still relevant
- Skip questions invalidated by previous answers
- If user provides ambiguous "Other" answer spanning areas, add follow-up to next batch

### Step 4: Propose Approaches

Use AskUserQuestion to present options:

```
Header: Approach
Question: Which approach should we take?
multiSelect: false
Options:
- Approach A: [brief] - Trade-off: [X]
- Approach B: [brief] - Trade-off: [Y] (Recommended)
- Approach C: [brief] - Trade-off: [Z]
```

Lead with your recommendation. Apply YAGNI ruthlessly.

### Step 5: Generate Validation Data

Compile validation data for plan-create:

- **Issue type:** Selected in Step 1
- **Questions used:** N / limit
- **Taxonomy coverage:** Status per area (Covered / Gap / N/A)
- **Clarification log:** Question → Answer → Integration point
- **Approach selected:** From Step 4

This data passes to plan-create for validation-checklist.md.

---

## Key Principles

| Principle | Why |
|-----------|-----|
| **Issue type first** | Branches workflow, sets question limit |
| **MultiSelect always** | Structured options, faster iteration |
| **Question limits** | Forces prioritization |
| **Taxonomy tracking** | Ensures coverage of important areas |
| **YAGNI ruthlessly** | Remove unnecessary features |

---

## Output

This skill produces **validation data**, not documents. The data flows to `plan-create` which generates:
- plan.md, context.md, tasks.md, validation-checklist.md

---

## Integration

**Invoked by:** `/plan.create` command (default behavior)
**Skipped by:** `/plan.create --fast`

**Standalone use:** Can be invoked directly via `plan-validate` skill for validation without document creation.
