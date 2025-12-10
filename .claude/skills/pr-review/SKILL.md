---
name: pr-review
description: Review GitHub PRs with inline comments and structured summaries. Use when reviewing PRs via gh CLI.
---

# PR Review Skill

Interactive GitHub PR review workflow: fetch PR, iterate findings with clarification, manage draft comments, submit when ready.

**Delegates to:** `code-review` for methodology, `code-implement` for language guidelines.

---

## When to Use

- Reviewing PRs on GitHub repositories
- When asked to review `owner/repo#N` or just `#N`
- Posting structured feedback with inline code comments

---

## Workflow

### Step 1: Configure Review

Use **AskUserQuestion** to gather configuration (see `code-review` for details):
- Focus areas: correctness, style, performance, security
- Severity threshold: blocking, high, all
- Scope: full, quick

### Step 2: Fetch PR Context

```bash
gh pr view {pr} --repo {owner}/{repo} --json title,body,files,commits,additions,deletions
gh pr diff {pr} --repo {owner}/{repo}
gh api repos/{owner}/{repo}/pulls/{pr} --jq '.head.sha'  # Get commit SHA
```

### Step 3: Check Existing Drafts

Fetch any pending review from previous session:

```bash
uv run ~/.claude/skills/pr-review/scripts/drafts.py list {owner}/{repo}#{pr}
```

If drafts exist, display them and offer to continue or discard.

### Step 4: Check Related Issues

```bash
gh issue view {issue} --repo {owner}/{repo} --json title,body
```

### Step 5: Delegate to Review Skills

**Detect language** from file extensions:
```bash
gh pr view {pr} --repo {owner}/{repo} --json files --jq '.files[].path' | \
  sed 's/.*\.//' | sort | uniq -c | sort -rn
```

**Load review methodology:**
- `code-review` - Generic review process and checklist

**Load language guidelines:**
- `code-implement/resources/languages/{language}/*` - Load language-specific resources based on file extensions

### Step 6: Reference Style Guides

Compare against:
- Project style guides (STYLE.md, CLAUDE.md)
- Established patterns from related issues

### Step 7: Iterate Findings with Clarification

For each potential issue identified:

1. **Present finding** - Show code context and concern
2. **Ask context-aware questions** via `AskUserQuestion` with `multiSelect`:
   - Type changes → "Is type widening intentional?"
   - Error handling removed → "Was this error path obsolete?"
   - Performance-sensitive code → "Acceptable trade-off?"
   - General → "Flag this?", "Severity level?"
3. **Batch decisions** - Allow selecting multiple findings to flag/dismiss

### Step 8: Create/Update Draft Comments

For each confirmed finding, add to pending review:

```bash
uv run ~/.claude/skills/pr-review/scripts/drafts.py add {owner}/{repo}#{pr} \
  --path {file_path} --position {diff_position} --body "{comment_body}"
```

To update an existing draft:
```bash
uv run ~/.claude/skills/pr-review/scripts/drafts.py edit {owner}/{repo}#{pr} \
  --comment-id {id} --body "{updated_body}"
```

To remove a draft:
```bash
uv run ~/.claude/skills/pr-review/scripts/drafts.py delete {owner}/{repo}#{pr} \
  --comment-id {id}
```

### Step 9: Submit or Keep Draft

Use **AskUserQuestion** to determine action:

**Options:**
- **Submit now** → Choose verdict (approve, request_changes, comment)
- **Keep as draft** → Leave pending for later continuation

To submit:
```bash
uv run ~/.claude/skills/pr-review/scripts/drafts.py submit {owner}/{repo}#{pr} \
  --verdict {approve|request_changes|comment} --body "{summary}"
```

To discard and start fresh:
```bash
uv run ~/.claude/skills/pr-review/scripts/drafts.py discard {owner}/{repo}#{pr}
```

---

## Key Gotchas

- **`position` vs `line`**: Use `position` (line number in diff), NOT file line number
- **`-F` vs `-f`**: Use `-F` for integers, `-f` for strings in gh API calls
- **Comment format**: Use `*italics*` for emphasis, supports suggestion blocks

---

## Scripts

- [scripts/drafts.py](scripts/drafts.py) - Manage draft comments

**Commands:**
| Command | Description |
|---------|-------------|
| `list` | Show pending review comments |
| `add` | Add draft comment to pending review |
| `edit` | Update existing draft comment |
| `delete` | Remove draft comment |
| `submit` | Submit review with verdict |
| `discard` | Delete pending review |

---

## Related Skills

- **code-review**: Review methodology (focus, severity, checklist)
- **code-implement**: Language guidelines and implementation patterns

---

## Reference

- `gh pr review --help`
- `gh api --help`
- `uv run ~/.claude/skills/pr-review/scripts/drafts.py --help`
