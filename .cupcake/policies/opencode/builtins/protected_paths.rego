# METADATA
# scope: package
# title: Protected Paths - Builtin Policy
# authors: ["Cupcake Builtins"]
# custom:
#   severity: HIGH
#   id: BUILTIN-PROTECTED-PATHS
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Edit", "Write", "MultiEdit", "NotebookEdit", "Bash"]
package cupcake.policies.builtins.protected_paths

import data.cupcake.helpers.shell_analysis as commands
import rego.v1

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	single_file_tools := {"Edit", "Write", "NotebookEdit"}
	input.tool_name in single_file_tools
	file_path := input.resolved_file_path
	file_path != null
	is_protected_path(file_path)
	decision := {
		"rule_id": "BUILTIN-PROTECTED-PATHS",
		"reason": concat("", [configured_message, " (", file_path, ")"]),
		"severity": "HIGH",
	}
}

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "MultiEdit"
	some edit in input.tool_input.edits
	file_path := edit.resolved_file_path
	file_path != null
	is_protected_path(file_path)
	decision := {
		"rule_id": "BUILTIN-PROTECTED-PATHS",
		"reason": concat("", [configured_message, " (", file_path, ")"]),
		"severity": "HIGH",
	}
}

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	command := input.tool_input.command
	lower_cmd := lower(command)
	not is_whitelisted_read_command(lower_cmd)
	some ppath in path_list
	contains_protected_reference(lower_cmd, ppath)
	decision := {
		"rule_id": "BUILTIN-PROTECTED-PATHS",
		"reason": concat("", [configured_message, " (only read operations allowed)"]),
		"severity": "HIGH",
	}
}

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	affected_dirs := input.affected_parent_directories
	count(affected_dirs) > 0
	some affected_dir in affected_dirs
	some ppath in path_list
	protected_is_child_of_affected(ppath, affected_dir)
	decision := {
		"rule_id": "BUILTIN-PROTECTED-PATHS-PARENT",
		"reason": concat("", [configured_message, " (", ppath, " would be affected by operation on ", affected_dir, ")"]),
		"severity": "HIGH",
	}
}

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	command := input.tool_input.command
	lower_cmd := lower(command)
	interpreters := ["python", "python3", "python2", "ruby", "perl", "node", "php"]
	some interp in interpreters
	regex.match(concat("", ["(^|\\s)", interp, "\\s+(-c|-e)\\s"]), lower_cmd)
	some ppath in path_list
	contains(lower_cmd, lower(ppath))
	decision := {
		"rule_id": "BUILTIN-PROTECTED-PATHS-SCRIPT",
		"reason": concat("", [configured_message, " (inline script mentions '", ppath, "')"]),
		"severity": "HIGH",
	}
}

is_protected_path(path) if {
	some ppath in path_list
	path_matches(path, ppath)
}

path_matches(path, pattern) if {
	lower(path) == lower(pattern)
}

path_matches(path, pattern) if {
	not contains(pattern, "/")
	not contains(pattern, "\\")
	endswith(lower(path), concat("/", [lower(pattern)]))
}

path_matches(path, pattern) if {
	not contains(pattern, "/")
	not contains(pattern, "\\")
	endswith(lower(path), concat("\\", [lower(pattern)]))
}

path_matches(path, pattern) if {
	endswith(pattern, "/")
	startswith(pattern, "/")
	startswith(lower(path), lower(pattern))
}

path_matches(path, pattern) if {
	endswith(pattern, "/")
	not startswith(pattern, "/")
	contains(lower(path), concat("/", [lower(pattern)]))
}

path_matches(path, pattern) if {
	not endswith(pattern, "/")
	startswith(pattern, "/")
	prefix := concat("", [lower(pattern), "/"])
	startswith(lower(path), prefix)
}

path_matches(path, pattern) if {
	not endswith(pattern, "/")
	not startswith(pattern, "/")
	prefix := concat("/", [lower(pattern), "/"])
	contains(lower(path), prefix)
}

path_matches(path, pattern) if {
	contains(pattern, "*")
	glob_match(lower(path), lower(pattern))
}

glob_match(path, pattern) if {
	regex_pattern := replace(replace(pattern, ".", "\\."), "*", ".*")
	regex_pattern_anchored := concat("", ["^", regex_pattern, "$"])
	regex.match(regex_pattern_anchored, path)
}

is_whitelisted_read_command(cmd) if {
	is_safe_read_verb(cmd)
	not startswith(cmd, "sed -i")
	not commands.has_output_redirect(cmd)
}

is_whitelisted_read_command(cmd) if {
	contains(cmd, "|")
	parts := split(cmd, "|")
	first_part := trim_space(parts[0])
	is_safe_pipe_verb(first_part)
}

is_safe_read_verb(cmd) if {
	safe_read_verbs := {
		"cat", "less", "more", "head", "tail", "grep", "egrep", "fgrep", "zgrep",
		"wc", "file", "stat", "ls", "find", "awk", "sed", "sort", "uniq",
		"diff", "cmp", "md5sum", "sha256sum", "hexdump", "strings", "od",
	}
	some verb in safe_read_verbs
	commands.has_verb(cmd, verb)
}

is_safe_pipe_verb(cmd) if {
	safe_pipe_verbs := {"cat", "less", "more", "head", "tail", "grep", "wc", "file", "stat", "ls"}
	some verb in safe_pipe_verbs
	commands.has_verb(cmd, verb)
}

contains_protected_reference(cmd, ppath) if {
	contains(cmd, lower(ppath))
}

contains_protected_reference(cmd, ppath) if {
	endswith(ppath, "/")
	path_without_slash := substring(lower(ppath), 0, count(ppath) - 1)
	contains(cmd, path_without_slash)
}

default configured_message := "This path is read-only and cannot be modified"

configured_message := input.builtin_config.protected_paths.message

default path_list := []

path_list := input.builtin_config.protected_paths.paths

protected_is_child_of_affected(ppath, affected_dir) if {
	affected_normalized := ensure_trailing_slash(affected_dir)
	startswith(lower(ppath), lower(affected_normalized))
}

protected_is_child_of_affected(ppath, affected_dir) if {
	lower(ppath) == lower(affected_dir)
}

protected_is_child_of_affected(ppath, affected_dir) if {
	not endswith(affected_dir, "/")
	prefix := concat("", [lower(affected_dir), "/"])
	startswith(lower(ppath), prefix)
}

ensure_trailing_slash(path) := path if {
	endswith(path, "/")
}

ensure_trailing_slash(path) := concat("", [path, "/"]) if {
	not endswith(path, "/")
}
