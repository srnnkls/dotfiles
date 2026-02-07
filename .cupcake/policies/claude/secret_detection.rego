# METADATA
# scope: package
# title: Secret Detection - Builtin Policy
# authors: ["Cupcake Builtins"]
# custom:
#   severity: HIGH
#   id: BUILTIN-SECRET-DETECTION
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Bash"]
#     required_signals: ["parsed_command"]
package cupcake.policies.claude.secret_detection

import data.cupcake.helpers.secret_file_detection as sd
import rego.v1

deny contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	parsed := input.signals.parsed_command
	sd.is_git_add(parsed)
	reason := sd.secret_file_reason(parsed)
	decision := {
		"rule_id": "BUILTIN-SECRET-DETECTION",
		"reason": reason,
		"severity": "HIGH",
	}
}
