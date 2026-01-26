# METADATA
# scope: package
# title: Task Transitions
# custom:
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Task"]
package cupcake.policies.claude.task_transitions

import rego.v1

add_context contains msg if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Task"
	input.tool_input.subagent_type == "task-reviewer"
	msg := concat("\n", [
		"PARALLEL REVIEWERS: Read validation.yaml review_config section.",
		"For each opencode reviewer, dispatch in the SAME message:",
		"  Bash(run_in_background=true): timeout 1200 opencode run --model \"{model}\" --variant {reasoning}-medium \"{prompt}\"",
		"True parallelism requires ALL tool calls (Task + Bash) in a single message.",
	])
}
