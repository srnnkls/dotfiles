# METADATA
# scope: package
# title: Post Edit Check - Builtin Policy
# authors: ["Cupcake Builtins"]
# custom:
#   severity: MEDIUM
#   id: BUILTIN-POST-EDIT
#   routing:
#     required_events: ["PostToolUse"]
#     required_tools: ["Edit", "Write", "MultiEdit", "NotebookEdit"]
package cupcake.policies.claude.builtins.post_edit_check

import rego.v1

ask contains decision if {
	input.hook_event_name == "PostToolUse"
	editing_tools := {"Edit", "Write", "MultiEdit", "NotebookEdit"}
	input.tool_name in editing_tools
	edited_file_path != ""
	ext := file_extension(edited_file_path)
	ext != ""
	validation_result := run_validation_for_extension(ext, edited_file_path)
	not validation_result.success
	question := concat("\n", [
		concat(" ", ["File validation failed for", edited_file_path]),
		validation_result.message,
		"",
		"Do you want to continue anyway?",
	])
	decision := {
		"rule_id": "BUILTIN-POST-EDIT",
		"reason": question,
		"question": question,
		"severity": "MEDIUM",
	}
}

add_context contains context_msg if {
	input.hook_event_name == "PostToolUse"
	editing_tools := {"Edit", "Write", "MultiEdit", "NotebookEdit"}
	input.tool_name in editing_tools
	edited_file_path != ""
	ext := file_extension(edited_file_path)
	ext != ""
	validation_result := run_validation_for_extension(ext, edited_file_path)
	validation_result.success
	context_msg := concat(" ", ["✓ Validation passed for", edited_file_path])
}

default edited_file_path := ""

edited_file_path := input.params.file_path

edited_file_path := input.params.path if {
	not input.params.file_path
}

file_extension(path) := ext if {
	parts := split(path, ".")
	count(parts) > 1
	ext := parts[count(parts) - 1]
}

file_extension(path) := "" if {
	parts := split(path, ".")
	count(parts) <= 1
}

run_validation_for_extension(ext, file_path) := result if {
	signal_name := concat("", ["__builtin_post_edit_", ext])
	signal_name in object.keys(input.signals)
	signal_result := input.signals[signal_name]
	result := parse_validation_result(signal_result, file_path)
}

run_validation_for_extension(ext, file_path) := {"success": true, "message": "No validation configured - FALLBACK"} if {
	signal_name := concat("", ["__builtin_post_edit_", ext])
	not signal_name in object.keys(input.signals)
}

parse_validation_result(signal_result, file_path) := result if {
	is_object(signal_result)
	"exit_code" in object.keys(signal_result)
	result := {
		"success": signal_result.exit_code == 0,
		"message": default_validation_message(signal_result, file_path),
	}
}

parse_validation_result(signal_result, file_path) := {"success": true, "message": signal_result} if {
	is_string(signal_result)
}

default_validation_message(signal_result, file_path) := signal_result.output if {
	signal_result.output != ""
}

default_validation_message(signal_result, file_path) := "Validation passed" if {
	signal_result.output == ""
	signal_result.exit_code == 0
}

default_validation_message(signal_result, file_path) := msg if {
	signal_result.output == ""
	signal_result.exit_code != 0
	msg := concat("", ["Validation failed with exit code ", format_int(signal_result.exit_code, 10)])
}
