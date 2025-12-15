# METADATA
# scope: package
# title: Workflow Transitions
# custom:
#   routing:
#     required_events: ["Stop", "SubagentStop"]
#     required_signals: ["stop_context"]
package cupcake.policies.claude.workflow_transitions

import rego.v1

# After ExitPlanMode, suggest spec-create
add_context contains msg if {
	input.hook_event_name == "Stop"
	input.signals.stop_context.exit_plan_mode == true
	msg := "Plan approved. Consider using `spec-create` skill to generate tracking documents."
}

# After any todo completion, suggest spec-update
add_context contains msg if {
	input.hook_event_name == "Stop"
	input.signals.stop_context.todo_state.any_completed == true
	not input.signals.stop_context.todo_state.all_completed
	msg := "Task completed. Consider using `spec-update` skill to sync task status."
}

# After all todos complete, suggest spec-archive
add_context contains msg if {
	input.hook_event_name == "Stop"
	input.signals.stop_context.todo_state.all_completed == true
	msg := "All tasks completed. Consider using `spec-archive` skill to archive the spec."
}

# After spec-create skill, suggest task-dispatch
add_context contains msg if {
	input.hook_event_name == "Stop"
	"spec-create" in input.signals.stop_context.invoked_skills
	msg := "Spec created. Consider using `task-dispatch` skill to begin task execution."
}

# After task-implementer subagent, suggest spec-update
add_context contains msg if {
	input.hook_event_name == "SubagentStop"
	some task in input.signals.stop_context.task_invocations
	task.subagent_type == "task-implementer"
	msg := "Implementation complete. Consider using `spec-update` skill to sync task status."
}
