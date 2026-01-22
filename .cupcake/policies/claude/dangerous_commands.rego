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

import rego.v1

deny contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	reason := violation_reason
	decision := {
		"rule_id": "BUILTIN-DANGEROUS-COMMANDS",
		"reason": reason,
		"severity": "HIGH",
	}
}

parsed := input.signals.parsed_command

violation_reason := "Dangerous command blocked: recursive deletion involving home directory" if {
	is_rm_home
}

violation_reason := "Dangerous command blocked: recursive deletion of critical system path" if {
	is_rm_critical_path
}

violation_reason := "Dangerous command blocked: dd writing to disk device" if {
	is_dd_to_device
}

violation_reason := "Dangerous command blocked: fork bomb pattern detected" if {
	is_fork_bomb
}

violation_reason := "Dangerous command blocked: mkfs on disk device" if {
	is_mkfs_device
}

# rm -rf targeting home directory (using parsed signal data)
is_rm_home if {
	some cmd in parsed.commands
	cmd.program == "rm"
	cmd.flags.recursive == true
	some path in cmd.resolved_paths
	is_home_path(path)
}

is_home_path(path) if startswith(path, "/home/")

is_home_path(path) if startswith(path, "/Users/")

# rm -rf targeting critical system paths
critical_path_prefixes := {"/etc", "/usr", "/bin", "/sbin", "/var", "/System"}

is_rm_critical_path if {
	some cmd in parsed.commands
	cmd.program == "rm"
	cmd.flags.recursive == true
	some path in cmd.resolved_paths
	is_critical_path(path)
}

is_critical_path(path) if path == "/"

is_critical_path(path) if {
	some prefix in critical_path_prefixes
	startswith(path, prefix)
}

# dd writing to block devices
is_dd_to_device if {
	some cmd in parsed.commands
	cmd.program == "dd"
	some arg in cmd.args
	startswith(arg, "of=/dev/")
	is_block_device(arg)
}

is_block_device(arg) if {
	regex.match(`of=/dev/(sd|hd|nvme|vd|xvd|disk|rdisk)[a-z0-9]*`, arg)
}

# Fork bomb patterns - still need regex since signal can't detect these
is_fork_bomb if {
	regex.match(`:\(\)\s*\{.*:\s*\|.*:\s*&.*\}`, input.tool_input.command)
}

is_fork_bomb if {
	regex.match(`\.\(\)\s*\{.*\.\s*\|.*\.\s*&.*\}`, input.tool_input.command)
}

is_fork_bomb if {
	cmd := input.tool_input.command
	contains(cmd, "fork")
	contains(cmd, "while")
	contains(cmd, "true")
}

# mkfs on raw devices
is_mkfs_device if {
	some cmd in parsed.commands
	cmd.program == "mkfs"
	some path in cmd.resolved_paths
	startswith(path, "/dev/")
}

is_mkfs_device if {
	some cmd in parsed.commands
	startswith(cmd.program, "mkfs.")
	some path in cmd.resolved_paths
	startswith(path, "/dev/")
}
