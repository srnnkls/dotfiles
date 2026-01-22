# METADATA
# scope: package
# title: Skill Suggestions
# custom:
#   routing:
#     required_events: ["UserPromptSubmit"]
package cupcake.policies.claude.skill_suggestions

import rego.v1

# code-debug: debugging keywords
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	debug_keywords := {
		"bug", "debug", "error", "failing", "broken", "not working",
		"crash", "exception", "traceback", "stack trace", "unexpected", "investigate",
	}
	some kw in debug_keywords
	contains(prompt, kw)
	msg := "Consider using `code-debug` skill for systematic debugging."
}

# code-debug: intent patterns
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	regex.match(`(fix|debug|investigate|find).*(bug|error|issue|problem)`, prompt)
	msg := "Consider using `code-debug` skill for systematic debugging."
}

# code-test: testing keywords
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	test_keywords := {"test", "tdd", "test-driven", "write test", "add test", "unit test", "test first", "red green"}
	some kw in test_keywords
	contains(prompt, kw)
	msg := "Consider using `code-test` skill for TDD workflow."
}

# code-test: implementation keywords (TDD applies)
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	impl_keywords := {"implement", "add feature", "create function", "write code", "new feature"}
	some kw in impl_keywords
	contains(prompt, kw)
	msg := "Consider using `code-test` skill for TDD workflow."
}

# code-review: review keywords
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	review_keywords := {"review", "code review", "check code", "review changes", "look over"}
	some kw in review_keywords
	contains(prompt, kw)
	msg := "Consider using `code-review` skill for code review methodology."
}

# spec-validate: spec keywords
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	spec_keywords := {
		"spec", "specification", "validate spec", "clarify requirements",
		"requirements", "scope", "unclear", "ambiguous",
	}
	some kw in spec_keywords
	contains(prompt, kw)
	msg := "Consider using `spec-validate` skill for requirements clarification."
}

# spec-create: create spec keywords
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	create_keywords := {
		"create spec", "document spec", "write spec", "spec documents",
		"done speccing", "ready to implement", "finalize spec",
	}
	some kw in create_keywords
	contains(prompt, kw)
	msg := "Consider using `spec-create` skill to generate spec documents."
}

# task-dispatch: dispatch keywords
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	dispatch_keywords := {
		"execute spec", "execute tasks", "run tasks",
		"dispatch tasks", "dispatch", "subagent", "parallel tasks",
	}
	some kw in dispatch_keywords
	contains(prompt, kw)
	msg := "Consider using `task-dispatch` skill for subagent execution."
}

# skill-create: skill keywords
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	skill_keywords := {"skill", "claude skill", "create skill", "new skill", "add skill", "slash command"}
	some kw in skill_keywords
	contains(prompt, kw)
	msg := "Consider using `skill-create` skill to build new skills."
}

# pr-review: PR keywords
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	pr_keywords := {"pr", "pull request", "github pr", "review pr", "gh pr"}
	some kw in pr_keywords
	contains(prompt, kw)
	msg := "Consider using `pr-review` skill for GitHub PR review."
}

# code-implement: coding guidelines/conventions keywords
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	guideline_keywords := {
		"commit guideline", "coding guideline", "coding standard", "code convention",
		"style guide", "naming convention", "best practice",
	}
	some kw in guideline_keywords
	contains(prompt, kw)
	msg := "Consider using `code-implement` skill for language-specific guidelines."
}
