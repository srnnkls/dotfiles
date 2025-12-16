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
package cupcake.policies.claude.dangerous_commands

import data.cupcake.helpers.commands
import rego.v1

deny contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	command := input.tool_input.command
	reason := violation_reason(command)
	decision := {
		"rule_id": "BUILTIN-DANGEROUS-COMMANDS",
		"reason": reason,
		"severity": "HIGH",
	}
}

violation_reason(cmd) := "Dangerous command blocked: recursive deletion of home directory" if {
	is_rm_home(cmd)
}

violation_reason(cmd) := "Dangerous command blocked: dd writing to disk device" if {
	is_dd_to_device(cmd)
}

violation_reason(cmd) := "Dangerous command blocked: fork bomb pattern detected" if {
	is_fork_bomb(cmd)
}

violation_reason(cmd) := "Dangerous command blocked: mkfs on disk device" if {
	is_mkfs_device(cmd)
}

# dd writing to block devices
is_dd_to_device(cmd) if {
	commands.has_verb(cmd, "dd")
	regex.match(`of=/dev/(sd|hd|nvme|vd|xvd|disk|rdisk)[a-z0-9]*`, cmd)
}

# Fork bomb patterns
is_fork_bomb(cmd) if {
	regex.match(`:\(\)\s*\{.*:\s*\|.*:\s*&.*\}`, cmd)
}

is_fork_bomb(cmd) if {
	regex.match(`\.\(\)\s*\{.*\.\s*\|.*\.\s*&.*\}`, cmd)
}

is_fork_bomb(cmd) if {
	contains(cmd, "fork")
	contains(cmd, "while")
	contains(cmd, "true")
}

# mkfs on raw devices
is_mkfs_device(cmd) if {
	commands.has_verb(cmd, "mkfs")
	regex.match(`/dev/(sd|hd|nvme|vd|xvd|disk)[a-z0-9]*`, cmd)
}

# rm -rf on home directory
is_rm_home(cmd) if {
	is_recursive_rm(cmd)
	targets_home(cmd)
}

is_recursive_rm(cmd) if {
	commands.has_verb(cmd, "rm")
	contains(cmd, "-r")
}

is_recursive_rm(cmd) if {
	commands.has_verb(cmd, "rm")
	contains(cmd, "-f")
	contains(cmd, "-r")
}

targets_home(cmd) if {
	regex.match(`(^|\s)~(\s|/|$)`, cmd)
}

targets_home(cmd) if {
	regex.match(`\$HOME(\s|/|$)`, cmd)
}

targets_home(cmd) if {
	regex.match(`\$\{HOME\}(\s|/|$)`, cmd)
}

targets_home(cmd) if {
	regex.match(`/home/[^/\s]+(\s|$)`, cmd)
}

targets_home(cmd) if {
	regex.match(`/Users/[^/\s]+(\s|$)`, cmd)
}
