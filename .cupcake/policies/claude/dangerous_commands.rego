# METADATA
# scope: package
# title: Dangerous Commands - Builtin Policy
# authors: ["Cupcake Builtins"]
# custom:
#   severity: HIGH
#   id: BUILTIN-DANGEROUS-COMMANDS
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Bash"]
#     required_signals: ["parsed_command"]
package cupcake.policies.claude.dangerous_commands

import data.cupcake.helpers.destructive_command_detection as dc
import rego.v1

deny contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	parsed := input.signals.parsed_command
	reason := dc.violation_reason(parsed, input.tool_input.command)
	decision := {
		"rule_id": "BUILTIN-DANGEROUS-COMMANDS",
		"reason": reason,
		"severity": "HIGH",
	}
}
