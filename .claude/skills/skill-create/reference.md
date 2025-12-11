# Skill Patterns Reference

Analysis of patterns from existing skills in this project.

## Skill Categories

### 1. Operational Skills (Workflow + State Changes)

**Examples:** `spec-create`, `spec-archive`

**Characteristics:**
- Multi-step workflow that modifies files/state
- Creates or moves files on disk
- Updates tracking documents
- Clear success criteria (files created, moved, updated)

**Pattern:**
```
1. Validate input
2. Gather context (read existing files)
3. Perform operations (create/move files)
4. Update indices/metadata
5. Report completion
```

**Templates:** Document templates, index templates
**Reference:** Best practices, troubleshooting

### 2. Generation Skills (Transform Input → Structured Output)

**Examples:** `spec-issues`

**Characteristics:**
- Transform one format to another
- Generate structured output from semi-structured input
- Often include helper scripts
- Reference authoritative framework docs

**Pattern:**
```
1. Validate source
2. Detect/parse input type
3. Apply templates
4. Generate output files
5. Provide usage instructions
```

**Templates:** Output formats, helper scripts
**Reference:** Link to comprehensive framework (don't duplicate)

### 3. Guidance Skills (Imperative Instructions)

**Examples:** `python-domain-types`, `python-composition`

**Characteristics:**
- Provide patterns and best practices
- Imperative style ("DO this", "DON'T do that")
- Code examples and snippets
- Reference detailed philosophy docs

**Pattern:**
```
- Core commands/principles
- Do/Don't examples
- Code patterns
- Integration with project standards
```

**Templates:** Code examples, patterns
**Reference:** Extended philosophy, detailed examples

## Structural Patterns

### SKILL.md Structure

**Length:** 200-300 lines ideal (under 500 max)

**Sections (in order):**
1. **Frontmatter** (name, description)
2. **Header** (title, brief description, reference link)
3. **When to Use** (specific scenarios)
4. **Workflow** (numbered steps)
5. **Templates** (list with links)
6. **Success Criteria** (checklist)
7. **Integration** (workflow context, related items)
8. **Reference** (link to reference docs)

### Template Organization

**Simple skills:** 1-3 templates
**Complex skills:** 3-5 templates + script

**Naming:**
- Descriptive: `archive-notes.md`, `create-issue.sh`
- Format suffix: `.md`, `.sh`, `.py`
- Use hyphens: `archive-index.md` not `archive_index.md`

### Reference Documentation

**Purpose:** Extended content that doesn't fit in SKILL.md

**Common files:**
- `reference.md` or `framework.md` - Links to authoritative docs
- `patterns.md` or `guidelines.md` - Extended examples and patterns
- `best-practices.md` - Additional guidelines

**Key principle:** Point to authoritative sources, don't duplicate them

## Description Patterns

**Format:** `[What]. Use when [when].`

**Examples:**
- "Create comprehensive planning documents. Use when starting large tasks, after plan acceptance, or for complex features."
- "Generate GitHub issue drafts from plan or spec directories. Use when converting plans to GitHub issues."
- "Archive completed development plans. Use when finishing tasks or moving completed work to archive."

**What to include:**
- What the skill does (capabilities)
- When it's appropriate (context)
- Key terms for discoverability

**What NOT to include:**
- Trigger strings ("Triggers: X, Y, Z")
- Implementation details
- Verbose explanations

## Progressive Disclosure

**Level 1 (Metadata):** Name + description loaded at startup
**Level 2 (SKILL.md):** Loaded when skill invoked
**Level 3 (Templates):** Loaded on-demand during execution
**Level 4 (Reference):** Loaded if user needs deep details

**Benefits:**
- Minimal startup context
- Information loaded as needed
- Scales to many skills
- Fast skill discovery

## Command → Skill Pattern

**Before (command with embedded logic):**
```markdown
---
description: Create planning documents
---

[500 lines of workflow, templates, examples]
```

**After (command delegates to skill):**

**Command (~20 lines):**
```markdown
---
description: Create planning documents for task
---

## User Input
$ARGUMENTS

## Task
Use the `skill-name` skill to {action}.

> **See**: `.claude/skills/skill-name/SKILL.md`
```

**Skill (structured capability):**
```
.claude/skills/skill-name/
├── SKILL.md (~200 lines)
├── templates/
└── reference/
```

## Integration Patterns

### With Commands
- Commands are thin wrappers (~20 lines)
- Commands delegate to skills
- Skills contain all logic

### With Other Skills
- Reference related skills in Integration section
- Don't duplicate - reference and compose

### With Project Docs
- Point to authoritative docs (CLAUDE.md, STYLE.md, .plan/issues/README.md)
- Don't copy - link and reference specific sections

## Anti-Patterns

**Don't:**
- Put trigger strings in description
- Exceed 500 lines in SKILL.md
- Duplicate comprehensive framework docs
- Use emojis (use text markers)
- Use relative paths from skill directory (use repo root)
- Create deeply nested template hierarchies
- Include information Claude already knows

**Do:**
- Keep SKILL.md focused and concise
- Extract templates to separate files
- Reference authoritative docs
- Use progressive disclosure
- Provide concrete examples
- Clear success criteria

## Testing Patterns

After creating a skill:

1. **Invoke via command:** Verify command delegation works
2. **Check description:** Can Claude discover it autonomously?
3. **Verify templates:** Do they load correctly?
4. **Test workflow:** Follow steps end-to-end
5. **Check paths:** All links work from repo root?
