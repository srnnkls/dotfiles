# METADATA
# scope: package
# title: Dotter Managed Paths Protection
# authors: ["User"]
# custom:
#   severity: HIGH
#   id: DOTTER-MANAGED-PATHS
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Edit", "Write", "MultiEdit", "NotebookEdit", "Bash"]
#     required_signals: ["dotter_config"]
package cupcake.policies.claude.dotter_managed_paths

import data.cupcake.helpers.dotter_path_matching as dp
import rego.v1

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name in {"Edit", "Write", "NotebookEdit"}
	file_path := input.original_file_path
	file_path != null
	dp.is_managed_path(file_path, managed_paths)
	decision := managed_path_decision(file_path)
}

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "MultiEdit"
	some edit in input.tool_input.edits
	file_path := edit.original_file_path
	file_path != null
	dp.is_managed_path(file_path, managed_paths)
	decision := managed_path_decision(file_path)
}

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	command := input.tool_input.command
	lower_cmd := lower(command)
	not dp.is_safe_read_command(lower_cmd)
	some managed_path in managed_paths
	contains(lower_cmd, lower(managed_path))
	decision := managed_path_decision(managed_path)
}

managed_path_decision(path) := {
	"rule_id": "DOTTER-MANAGED-PATHS",
	"reason": concat("", ["Path is managed by dotter - edit the source in ~/dotfiles instead (", path, ")"]),
	"severity": "HIGH",
}

default managed_paths := []

managed_paths := input.signals.dotter_config.managed_paths
