# METADATA
# scope: package
# title: Rulebook Security Guardrails - Builtin Policy
# authors: ["Cupcake Builtins"]
# custom:
#   severity: HIGH
#   id: BUILTIN-RULEBOOK-SECURITY
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Edit", "Write", "MultiEdit", "NotebookEdit", "Read", "Grep", "Glob", "Bash", "Task", "WebFetch"]
package cupcake.policies.builtins.rulebook_security_guardrails

import data.cupcake.helpers.shell_analysis as commands
import rego.v1

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	file_operation_tools := {
		"Edit", "Write", "MultiEdit", "NotebookEdit",
		"Read", "Grep", "Glob", "WebFetch", "Task",
	}
	input.tool_name in file_operation_tools
	resolved_file_path != ""
	is_protected_path(resolved_file_path)
	decision := {
		"rule_id": "BUILTIN-RULEBOOK-SECURITY",
		"reason": concat("", [configured_message, " (blocked file operation on ", resolved_file_path, ")"]),
		"severity": "HIGH",
	}
}

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	command := lower(input.tool_input.command)
	some protected_path in protected_paths
	contains_protected_reference(command, protected_path)
	decision := {
		"rule_id": "BUILTIN-RULEBOOK-SECURITY",
		"reason": concat("", [configured_message, " (detected protected path reference in bash command)"]),
		"severity": "HIGH",
	}
}

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	command := lower(input.tool_input.command)
	some protected_path in protected_paths
	commands.symlink_involves_path(command, protected_path)
	decision := {
		"rule_id": "BUILTIN-RULEBOOK-SECURITY",
		"reason": concat("", [configured_message, " (symlink creation involving protected path is not permitted)"]),
		"severity": "HIGH",
	}
}

is_protected_path(path) if {
	some protected_path in protected_paths
	path_matches(path, protected_path)
}

path_matches(path, pattern) if {
	lower(path) == lower(pattern)
}

path_matches(path, pattern) if {
	contains(lower(path), lower(pattern))
}

path_matches(path, pattern) if {
	not endswith(pattern, "/")
	pattern_with_slash := concat("", [lower(pattern), "/"])
	contains(lower(path), pattern_with_slash)
}

path_matches(path, pattern) if {
	endswith(pattern, "/")
	pattern_without_slash := substring(pattern, 0, count(pattern) - 1)
	path_suffix := concat("", ["/", lower(pattern_without_slash)])
	endswith(lower(path), path_suffix)
}

path_matches(path, pattern) if {
	endswith(pattern, "/")
	pattern_without_slash := substring(pattern, 0, count(pattern) - 1)
	contains(lower(path), lower(pattern_without_slash))
}

contains_protected_reference(cmd, protected_path) if {
	contains(cmd, lower(protected_path))
}

contains_protected_reference(cmd, protected_path) if {
	endswith(protected_path, "/")
	path_without_slash := substring(lower(protected_path), 0, count(protected_path) - 1)
	contains(cmd, path_without_slash)
}

default configured_message := "Cupcake configuration files are protected from modification"

configured_message := input.builtin_config.rulebook_security_guardrails.message

default file_path_from_tool_input := ""

file_path_from_tool_input := input.tool_input.file_path

file_path_from_tool_input := input.tool_input.path if {
	not input.tool_input.file_path
}

file_path_from_tool_input := input.tool_input.pattern if {
	not input.tool_input.file_path
	not input.tool_input.path
}

file_path_from_tool_input := input.tool_input.url if {
	not input.tool_input.file_path
	not input.tool_input.path
	not input.tool_input.pattern
}

file_path_from_tool_input := input.tool_input.prompt if {
	not input.tool_input.file_path
	not input.tool_input.path
	not input.tool_input.pattern
	not input.tool_input.url
}

file_path_from_tool_input := input.tool_input.notebook_path if {
	not input.tool_input.file_path
	not input.tool_input.path
	not input.tool_input.pattern
	not input.tool_input.url
	not input.tool_input.prompt
}

file_path_from_tool_input := input.params.file_path if {
	not input.tool_input.file_path
	not input.tool_input.path
	not input.tool_input.pattern
	not input.tool_input.url
	not input.tool_input.prompt
	not input.tool_input.notebook_path
}

file_path_from_tool_input := input.params.path if {
	not input.tool_input.file_path
	not input.tool_input.path
	not input.tool_input.pattern
	not input.tool_input.url
	not input.tool_input.prompt
	not input.tool_input.notebook_path
	not input.params.file_path
}

file_path_from_tool_input := input.params.pattern if {
	not input.tool_input.file_path
	not input.tool_input.path
	not input.tool_input.pattern
	not input.tool_input.url
	not input.tool_input.prompt
	not input.tool_input.notebook_path
	not input.params.file_path
	not input.params.path
}

default resolved_file_path := ""

resolved_file_path := file_path_from_tool_input if {
	input.tool_name == "Glob"
}

resolved_file_path := input.resolved_file_path if {
	input.tool_name != "Glob"
	input.resolved_file_path != ""
}

resolved_file_path := file_path_from_tool_input if {
	input.tool_name != "Glob"
	input.resolved_file_path == ""
}

default protected_paths := [".cupcake/"]

protected_paths := input.builtin_config.rulebook_security_guardrails.protected_paths
