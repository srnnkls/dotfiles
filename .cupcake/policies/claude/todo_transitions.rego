# METADATA
# scope: package
# title: Todo Workflow Transitions
# custom:
#   routing:
#     required_events: ["PostToolUse"]
#     required_tools: ["TodoWrite"]
package cupcake.policies.claude.todo_transitions

import rego.v1

todos := input.tool_input.todos

all_completed if {
	count(todos) > 0
	every todo in todos {
		todo.status == "completed"
	}
}

any_completed if {
	some todo in todos
	todo.status == "completed"
}

add_context contains msg if {
	input.hook_event_name == "PostToolUse"
	input.tool_name == "TodoWrite"
	all_completed
	msg := "All tasks completed. Consider using `spec-archive` skill to archive the spec."
}

add_context contains msg if {
	input.hook_event_name == "PostToolUse"
	input.tool_name == "TodoWrite"
	any_completed
	not all_completed
	msg := "Task completed. Consider using `spec-update` skill to sync task status."
}
