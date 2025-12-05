---
name: pr-review
description: Review GitHub PRs with inline comments and structured summaries. Use when reviewing PRs via gh CLI.
---

# PR Review Skill

GitHub-specific PR review workflow: fetch PR, generate review artifact, push comments.

**Delegates to:** `code-review` for methodology, `code-write` for language guidelines.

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

### Step 3: Check Related Issues

```bash
gh issue view {issue} --repo {owner}/{repo} --json title,body
```

### Step 4: Delegate to Review Skills

**Detect language** from file extensions:
```bash
gh pr view {pr} --repo {owner}/{repo} --json files --jq '.files[].path' | \
  sed 's/.*\.//' | sort | uniq -c | sort -rn
```

**Load review methodology:**
- `code-review` - Generic review process and checklist

**Load language guidelines:**
- `code-write/resources/python/*` - For Python PRs

### Step 5: Reference Style Guides

Compare against:
- Project style guides (STYLE.md, CLAUDE.md)
- Established patterns from related issues

### Step 6: Generate YAML Artifact

Create `./reviews/{owner}-{repo}-{pr}.yaml` using:
- [templates/review-artifact.yaml](templates/review-artifact.yaml)

```bash
mkdir -p ./reviews
# Claude writes the YAML artifact
```

### Step 7: Push Review

```bash
# Dry run - inspect without pushing
uv run ~/.claude/skills/pr-review/scripts/push-review.py \
  ./reviews/{owner}-{repo}-{pr}.yaml --dry-run

# Push to GitHub
uv run ~/.claude/skills/pr-review/scripts/push-review.py \
  ./reviews/{owner}-{repo}-{pr}.yaml

# Options:
#   --dry-run, -n          Show what would be posted
#   --only-summary, -s     Post only review summary
#   --filter-severity, -f  Filter by severity (critical, high, medium)
```

---

## Key Gotchas

- **`position` vs `line`**: Use `position` (line number in diff)
- **`-F` vs `-f`**: Use `-F` for integers, `-f` for strings
- **Comment format**: Use `*italics*` for emphasis

---

## Templates

- [templates/review-artifact.yaml](templates/review-artifact.yaml) - YAML output format
- [templates/review-summary.md](templates/review-summary.md) - Review summary format

## Scripts

- [scripts/push-review.py](scripts/push-review.py) - Push YAML to GitHub

---

## Related Skills

- **code-review**: Review methodology (focus, severity, checklist)
- **code-write**: Language guidelines (Python patterns, anti-patterns)

---

## Reference

- `gh pr review --help`
- `gh api --help`
- `uv run push-review.py --help`
