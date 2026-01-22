# METADATA
# scope: package
# title: Task Dispatch Phase Reminders
# custom:
#   routing:
#     required_events: ["PostToolUse"]
#     required_tools: ["Task"]
package cupcake.policies.claude.task_dispatch_reminders

import rego.v1

# After tester completes: remind about implementer phase
add_context contains msg if {
	input.hook_event_name == "PostToolUse"
	input.tool_name == "Task"
	input.tool_input.subagent_type == "task-tester"
	msg := "NEXT PHASE: Dispatch task-implementer. Ensure subagent invokes `/code-implement` and reads loqui (`resources/loqui/languages/<lang>/`)."
}

# After implementer completes: remind about reviewer phase
add_context contains msg if {
	input.hook_event_name == "PostToolUse"
	input.tool_name == "Task"
	input.tool_input.subagent_type == "task-implementer"
	msg := "NEXT PHASE: Dispatch task-reviewer. Ensure subagent invokes `/code-review` for review methodology."
}

# After reviewer completes: remind about next steps
add_context contains msg if {
	input.hook_event_name == "PostToolUse"
	input.tool_name == "Task"
	input.tool_input.subagent_type == "task-reviewer"
	msg := "BATCH COMPLETE: Synthesize review feedback, fix critical/high issues, then commit and proceed to next batch."
}
