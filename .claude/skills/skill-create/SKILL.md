---
name: skill-create
description: Create new Claude Code skills following project patterns and best practices. Use when building new skills, extracting reusable capabilities, or converting commands to skills.
---

# Skill Create Skill

Create well-structured skills following progressive disclosure and project conventions.

> **Reference**: See [reference.md](reference.md) for project-specific patterns and [best-practices.md](best-practices.md) for comprehensive Anthropic guidance.

---

## When to Use

Create a skill when:
- Building reusable capability that Claude should autonomously discover
- Converting a command to skill-based architecture
- Extracting common patterns into reusable form
- Creating domain-specific workflows with templates

---

## Workflow

### Step 1: Determine Skill Name and Description

**Name pattern:** `<namespace>[-<subnamespace>]-<action>`

| Component | Description | Examples |
|-----------|-------------|----------|
| `namespace` | Domain/category | `code`, `plan`, `git`, `task`, `pr` |
| `subnamespace` | Optional refinement | `review`, `worktree`, `completion` |
| `action` | Verb describing what it does | `create`, `update`, `verify`, `debug` |

**Examples:**
- `code-debug` (namespace-action)
- `code-review-receive` (namespace-subnamespace-action)
- `git-worktree-use` (namespace-subnamespace-action)
- `task-completion-verify` (namespace-subnamespace-action)
- `spec-issues-create` (namespace-subnamespace-action)

**Description format:**
```
[What it does]. Use when [context for when to use it].
```

**DO NOT include trigger strings in description** - those belong in skill-rules.json if needed.

### Step 2: Create Directory Structure

```bash
mkdir -p .claude/skills/{skill-name}/templates
mkdir -p .claude/skills/{skill-name}/scripts  # If needed
```

**Structure:**
```
.claude/skills/{skill-name}/
├── SKILL.md              # Main skill file (~200-300 lines)
├── templates/            # Document templates (.md)
│   └── *.md
├── scripts/              # Executable scripts (.sh, .py)
│   └── *.sh
└── reference.md          # Additional documentation
```

### Step 3: Create SKILL.md

Use [templates/SKILL.template.md](templates/SKILL.template.md) as starting point. The template includes:
- YAML frontmatter (`name`, `description`)
- Standard sections (When to Use, Workflow, Templates, Success Criteria, Integration, Reference)
- Placeholder markers (`{skill-name}`, `{description}`, etc.)
- Example structure for workflow steps

**Key principles:**
- Keep SKILL.md <200 LOC (soft target, 500 hard limit)
- Progressive disclosure: SKILL.md → supporting docs → reference
- Include concrete examples, no emojis
- Reference authoritative docs (don't duplicate)

### Step 4: Extract Templates

Move repeated content to separate template files:

**For markdown templates:**
```markdown
# [Placeholder Name]

{Template content with [placeholders]}
```

**For script templates:**
```bash
#!/bin/bash
# {Description}
# Usage: {usage}

set -e

{Script with [PLACEHOLDER] markers}
```

### Step 5: Create Reference Documentation

Use `reference/` for:
- Extended examples
- Best practices
- Pointers to authoritative docs
- Troubleshooting guides

**DO:**
- Point to existing comprehensive docs (.plan/issues/README.md, CLAUDE.md, STYLE.md)
- Extract patterns and guidelines
- Provide concrete examples

**DON'T:**
- Duplicate comprehensive framework docs
- Create redundant documentation
- Add information Claude already knows

### Step 6: Update Related Command (if applicable)

If creating skill for existing command, refactor command to ~20 lines:

```markdown
---
description: {Brief description}
---

## User Input

```text
$ARGUMENTS
```

## Task

Use the `{skill-name}` skill to {what to do}.

**{Parameter name}:** `$ARGUMENTS` ({required/optional} - {description})

Follow the {skill-name} skill workflow to {steps}.

> **See**: `.claude/skills/{skill-name}/SKILL.md` for complete workflow.
```

---

## Template Patterns

Three common skill types:
- **Operational** (spec-create, spec-archive): Multi-step workflow with state changes, document templates
- **Generation** (spec-issues): Transform input to structured output, format templates, scripts
- **Guidance** (python-*): Imperative instructions, code examples, extended patterns

---

## Examples

See these skills for patterns:
- `spec-create`: Operational with document templates
- `spec-issues`: Generation with framework reference
- `spec-archive`: Operational with completion handling
- `python-domain-types`: Guidance with code patterns

---

## Success Criteria

- Name follows `<namespace>[-<subnamespace>]-<action>` pattern
- Directory created with templates/ and reference/
- SKILL.md under 300 lines
- Clear description (what + when)
- Workflow steps numbered and actionable
- Templates extracted to separate files
- Reference docs point to authoritative sources
- Paths relative to repo root
- No emojis (text markers only)
- Related command refactored (if applicable)

---

## Integration

**When to use:**
- Creating new reusable capabilities
- Converting commands to skills
- Establishing new patterns

**Related:**
- Docs: Claude Code skills documentation
- Skills: All existing skills serve as examples
- Commands: Commands delegate to skills

---

## Reference

- [reference.md](reference.md) - Project-specific patterns from existing skills
- [best-practices.md](best-practices.md) - Comprehensive Anthropic skill authoring guide
