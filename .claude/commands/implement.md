---
description: Execute implementation tasks - routes to task-dispatch for specs, or code/docs-implement for ad-hoc work
---

Determine implementation mode:

**1. Check for active specs:**
- Look in `./specs/active/*/` for spec directories
- If found, read `dependencies.md` for parallelization info

**2. Resolve spec ambiguity (use AskUserQuestion):**
- **Multiple specs exist** → Ask which spec to use (pre-select based on request context)
- **Request contradicts active spec** → Ask whether to proceed with spec or handle request separately

**3. Route based on context:**

- **Spec exists** → Summarize parallelization from `dependencies.md`, then invoke `task-dispatch` skill
- **No spec, code context** → Invoke `code-implement` skill
- **No spec, docs context** → Invoke `docs-implement` skill

**Parallelization guidance (when spec exists):**
Before dispatching, summarize from `dependencies.md`:
- Which tasks can run in parallel (`[P]` marker)
- Phase dependencies that require sequential execution
- Estimated batch structure

Use the Skill tool to invoke the appropriate skill.

**User's request:**
```text
$ARGUMENTS
```
