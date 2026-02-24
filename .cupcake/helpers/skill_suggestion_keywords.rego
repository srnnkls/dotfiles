# METADATA
# scope: package
# description: Shared skill suggestion keyword sets and messages
package cupcake.helpers.skill_suggestion_keywords

import rego.v1

shared := [
	{
		"keywords": {
			"bug", "debug", "error", "failing", "broken", "not working",
			"crash", "exception", "traceback", "stack trace", "unexpected", "investigate",
		},
		"msg": "Consider using `code-debug` skill for systematic debugging.",
	},
	{
		"keywords": {"test", "tdd", "test-driven", "write test", "add test", "unit test", "test first", "red green"},
		"msg": "Consider using `code-test` skill for TDD workflow.",
	},
	{
		"keywords": {"implement", "add feature", "create function", "write code", "new feature"},
		"msg": "Consider using `code-test` skill for TDD workflow.",
	},
	{
		"keywords": {"review", "code review", "check code", "review changes", "look over"},
		"msg": "Consider using `code-review` skill for code review methodology.",
	},
	{
		"keywords": {
			"spec", "specification", "validate spec", "clarify requirements",
			"requirements", "scope", "unclear", "ambiguous",
		},
		"msg": "Consider using `spec-validate` skill for requirements clarification.",
	},
	{
		"keywords": {
			"create spec", "document spec", "write spec", "spec documents",
			"done speccing", "ready to implement", "finalize spec",
		},
		"msg": "Consider using `spec-create` skill to generate spec documents.",
	},
	{
		"keywords": {
			"execute spec", "execute tasks", "run tasks",
			"dispatch tasks", "dispatch", "subagent", "parallel tasks",
		},
		"msg": "Consider using `task-dispatch` skill for subagent execution.",
	},
	{
		"keywords": {"skill", "create skill", "new skill", "add skill", "slash command"},
		"msg": "Consider using `skill-create` skill to build new skills.",
	},
	{
		"keywords": {"pr", "pull request", "github pr", "review pr", "gh pr"},
		"msg": "Consider using `pr-review` skill for GitHub PR review.",
	},
	{
		"keywords": {
			"commit guideline", "coding guideline", "coding standard", "code convention",
			"style guide", "naming convention", "best practice",
		},
		"msg": "Consider using `code-implement` skill for language-specific guidelines.",
	},
	{
		"keywords": {"worktree"},
		"msg": "Consider using `git-worktree-use` skill for safe worktree creation.",
	},
]

debug_intent_pattern := `(fix|debug|investigate|find).*(bug|error|issue|problem)`

debug_intent_msg := "Consider using `code-debug` skill for systematic debugging."
