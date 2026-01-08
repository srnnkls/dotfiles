# AGENTS

<skills_system priority="1">

## Available Skills

<!-- SKILLS_TABLE_START -->
<usage>
When users ask you to perform tasks, check if any of the available skills below can help complete the task more effectively. Skills provide specialized capabilities and domain knowledge.

How to use skills:
- Invoke: Bash("openskills read <skill-name>")
- The skill content will load with detailed instructions on how to complete the task
- Base directory provided in output for resolving bundled resources (references/, scripts/, assets/)

Usage notes:
- Only use skills listed in <available_skills> below
- Do not invoke a skill that is already loaded in your context
- Each skill invocation is stateless
</usage>

<available_skills>

<skill>
<name>code-debug</name>
<description>Systematic debugging with root cause tracing. Use when encountering bugs, test failures, or unexpected behavior - find root cause before attempting fixes, trace backward through call chain.</description>
<location>project</location>
</skill>

<skill>
<name>code-implement</name>
<description>Language-specific coding guidelines. Use when implementing code in Python or other supported languages.</description>
<location>project</location>
</skill>

<skill>
<name>code-review</name>
<description>Code review methodology. Use when reviewing code locally or preparing for a PR review.</description>
<location>project</location>
</skill>

<skill>
<name>code-review-receive</name>
<description>Technical evaluation of code review feedback. Use when receiving review feedback - requires verification before implementing, no performative agreement, push back when technically wrong.</description>
<location>project</location>
</skill>

<skill>
<name>code-test</name>
<description>Enforce test-driven development (RED-GREEN-REFACTOR). Use when implementing features, fixing bugs, or changing behavior - write failing test first, then minimal code to pass.</description>
<location>project</location>
</skill>

<skill>
<name>debate-start</name>
<description>Start structured red vs. blue team debates via subagents. Use when exploring a topic from multiple adversarial perspectives.</description>
<location>project</location>
</skill>

<skill>
<name>docs-implement</name>
<description>General reference documents by domain. Use when creating architecture docs, strategy documents, specs, or guides.</description>
<location>project</location>
</skill>

<skill>
<name>dotfiles-manage</name>
<description>Manage dotfiles using dotter (symlink manager and templater). Use when deploying, adding, removing, or organizing configuration files in ~/dotfiles.</description>
<location>project</location>
</skill>

<skill>
<name>git-worktree-use</name>
<description>Create isolated git worktrees with safety verification. Use when starting feature work needing isolation or before executing plans - systematic directory selection and baseline verification.</description>
<location>project</location>
</skill>

<skill>
<name>hooks-test</name>
<description>Test Claude Code hooks in isolation and via integration. Use when developing, debugging, or validating hook behavior.</description>
<location>project</location>
</skill>

<skill>
<name>pr-review</name>
<description>Review GitHub PRs with inline comments and structured summaries. Use when reviewing PRs via gh CLI.</description>
<location>project</location>
</skill>

<skill>
<name>skill-create</name>
<description>Create new Claude Code skills following project patterns and best practices. Use when building new skills, extracting reusable capabilities, or converting commands to skills.</description>
<location>project</location>
</skill>

<skill>
<name>spec-archive</name>
<description>Archive completed development specs from ./specs/active/ to ./specs/archive/, updating documents with completion status and maintaining archive index. Use when finishing tasks or moving completed work to archive.</description>
<location>project</location>
</skill>

<skill>
<name>spec-clarify</name>
<description>Resolve ambiguities and markers in validation.yaml interactively. Updates spec docs directly with full audit trail.</description>
<location>project</location>
</skill>

<skill>
<name>spec-create</name>
<description>Create spec documents (spec.md, context.md, tasks.yaml, dependencies.yaml, validation.yaml). Receives validation data from spec-validate.</description>
<location>project</location>
</skill>

<skill>
<name>spec-issues-create</name>
<description>Generate GitHub issue drafts from spec directories, creating initiative/feature/task markdown files with gh CLI commands. Use when converting specs to GitHub issues or setting up issue tracking for features.</description>
<location>project</location>
</skill>

<skill>
<name>spec-update</name>
<description>Update spec documents by analyzing git history to sync task status with reality.</description>
<location>project</location>
</skill>

<skill>
<name>spec-validate</name>
<description>Validation loop for speccing. Clarifies requirements through structured questioning before document creation.</description>
<location>project</location>
</skill>

<skill>
<name>task-completion-verify</name>
<description>Evidence-based completion claims. Use before claiming work is complete, fixed, or passing - requires running verification commands and confirming output before any success claims.</description>
<location>project</location>
</skill>

<skill>
<name>task-dispatch</name>
<description>Subagent-driven task execution with TDD workflow. Dispatches tester subagent (writes failing tests) then implementer subagent (makes tests pass), with batch review.</description>
<location>project</location>
</skill>

</available_skills>
<!-- SKILLS_TABLE_END -->

</skills_system>
