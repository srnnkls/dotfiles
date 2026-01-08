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

import data.cupcake.helpers.commands
import rego.v1

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	single_file_tools := {"Edit", "Write", "NotebookEdit"}
	input.tool_name in single_file_tools
	file_path := input.original_file_path
	file_path != null
	is_managed_path(file_path)
	decision := {
		"rule_id": "DOTTER-MANAGED-PATHS",
		"reason": concat("", ["Path is managed by dotter - edit the source in ~/dotfiles instead (", file_path, ")"]),
		"severity": "HIGH",
	}
}

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "MultiEdit"
	some edit in input.tool_input.edits
	file_path := edit.original_file_path
	file_path != null
	is_managed_path(file_path)
	decision := {
		"rule_id": "DOTTER-MANAGED-PATHS",
		"reason": concat("", ["Path is managed by dotter - edit the source in ~/dotfiles instead (", file_path, ")"]),
		"severity": "HIGH",
	}
}

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	command := input.tool_input.command
	lower_cmd := lower(command)
	not is_safe_read_command(lower_cmd)
	some managed_path in managed_paths
	contains(lower_cmd, lower(managed_path))
	decision := {
		"rule_id": "DOTTER-MANAGED-PATHS",
		"reason": concat("", ["Path is managed by dotter - edit the source in ~/dotfiles instead (", managed_path, ")"]),
		"severity": "HIGH",
	}
}

is_managed_path(path) if {
	some managed_path in managed_paths
	path_matches(path, managed_path)
}

path_matches(path, pattern) if {
	lower(path) == lower(pattern)
}

path_matches(path, pattern) if {
	prefix := concat("", [lower(pattern), "/"])
	startswith(lower(path), prefix)
}

is_safe_read_command(cmd) if {
	safe_verbs := {
		"cat", "less", "more", "head", "tail", "grep", "egrep", "fgrep",
		"wc", "file", "stat", "ls", "find", "diff", "cmp",
	}
	some verb in safe_verbs
	commands.has_verb(cmd, verb)
	not commands.has_output_redirect(cmd)
}

default managed_paths := []

managed_paths := input.signals.dotter_config.managed_paths
