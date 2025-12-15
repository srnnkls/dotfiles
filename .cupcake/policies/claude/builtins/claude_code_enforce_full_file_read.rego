# METADATA
# scope: package
# title: Enforce Full File Read - Builtin Policy
# authors: ["Cupcake Builtins"]
# custom:
#   severity: MEDIUM
#   id: BUILTIN-ENFORCE-FULL-READ
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Read"]
package cupcake.policies.claude.builtins.claude_code_enforce_full_file_read

import rego.v1

deny contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Read"
	has_partial_read_params
	decision := {
		"rule_id": "BUILTIN-ENFORCE-FULL-READ",
		"reason": configured_message,
		"severity": "MEDIUM",
	}
}

has_partial_read_params if {
	"offset" in object.keys(input.tool_input)
}

has_partial_read_params if {
	"limit" in object.keys(input.tool_input)
}

default configured_message := "Please read the entire file first (files under 2000 lines must be read completely)"

configured_message := input.builtin_config.claude_code_enforce_full_file_read.message

default max_lines_threshold := 2000

max_lines_threshold := input.builtin_config.claude_code_enforce_full_file_read.max_lines
