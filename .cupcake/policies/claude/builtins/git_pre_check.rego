# METADATA
# scope: package
# title: Git Pre-Check - Builtin Policy
# authors: ["Cupcake Builtins"]
# custom:
#   severity: HIGH
#   id: BUILTIN-GIT-CHECK
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Bash"]
package cupcake.policies.claude.builtins.git_pre_check

import rego.v1

halt contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	command := lower(input.params.command)
	is_git_operation(command)
	failed_checks := [check |
		some check in all_checks
		not check.success
	]
	count(failed_checks) > 0
	failure_messages := [msg |
		some check in failed_checks
		msg := concat("", ["- ", check.message])
	]
	failure_list := concat("\n", failure_messages)
	reason := concat("\n", ["Git pre-checks failed:", failure_list])
	decision := {
		"rule_id": "BUILTIN-GIT-CHECK",
		"reason": reason,
		"severity": "HIGH",
	}
}

is_git_operation(cmd) if {
	git_patterns := {"git commit", "git push", "git merge"}
	some pattern in git_patterns
	contains(cmd, pattern)
}

default all_checks := []

all_checks := results if {
	check_signals := [name |
		some name, _ in input.signals
		startswith(name, "__builtin_git_check_")
	]
	results := [result |
		some signal_name in check_signals
		signal_result := input.signals[signal_name]
		result := evaluate_check(signal_name, signal_result)
	]
	count(results) > 0
}

evaluate_check(name, result) := {
	"name": clean_signal_name(name),
	"success": result.exit_code == 0,
	"message": check_message(result),
} if {
	is_object(result)
}

evaluate_check(name, result) := {
	"name": clean_signal_name(name),
	"success": true,
	"message": result,
} if {
	is_string(result)
}

clean_signal_name(signal_name) := concat("Check ", [parts[1]]) if {
	parts := split(signal_name, "__builtin_git_check_")
	count(parts) > 1
}

clean_signal_name(signal_name) := signal_name if {
	parts := split(signal_name, "__builtin_git_check_")
	count(parts) <= 1
}

check_message(result) := result.output if {
	result.output != ""
}

check_message(result) := "Check passed" if {
	result.output == ""
	result.exit_code == 0
}

check_message(result) := concat("", ["Check failed with exit code ", format_int(result.exit_code, 10)]) if {
	result.output == ""
	result.exit_code != 0
}
