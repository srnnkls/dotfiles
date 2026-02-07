# METADATA
# scope: package
# description: Pattern matching for destructive shell commands (rm -rf /, dd to devices, fork bombs, mkfs)
package cupcake.helpers.destructive_command_detection

import rego.v1

critical_path_prefixes := {"/etc", "/usr", "/bin", "/sbin", "/var", "/System"}

is_rm_home(parsed) if {
	some cmd in parsed.commands
	cmd.program == "rm"
	cmd.flags.recursive == true
	some path in cmd.resolved_paths
	is_home_path(path)
}

is_home_path(path) if startswith(path, "/home/")

is_home_path(path) if startswith(path, "/Users/")

is_rm_critical_path(parsed) if {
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

is_dd_to_device(parsed) if {
	some cmd in parsed.commands
	cmd.program == "dd"
	some arg in cmd.args
	startswith(arg, "of=/dev/")
	is_block_device(arg)
}

is_block_device(arg) if {
	regex.match(`of=/dev/(sd|hd|nvme|vd|xvd|disk|rdisk)[a-z0-9]*`, arg)
}

is_fork_bomb(command) if {
	regex.match(`:\(\)\s*\{.*:\s*\|.*:\s*&.*\}`, command)
}

is_fork_bomb(command) if {
	regex.match(`\.\(\)\s*\{.*\.\s*\|.*\.\s*&.*\}`, command)
}

is_fork_bomb(command) if {
	contains(command, "fork")
	contains(command, "while")
	contains(command, "true")
}

is_mkfs_device(parsed) if {
	some cmd in parsed.commands
	cmd.program == "mkfs"
	some path in cmd.resolved_paths
	startswith(path, "/dev/")
}

is_mkfs_device(parsed) if {
	some cmd in parsed.commands
	startswith(cmd.program, "mkfs.")
	some path in cmd.resolved_paths
	startswith(path, "/dev/")
}

violation_reason(parsed, command) := "Dangerous command blocked: recursive deletion of home directory" if {
	is_rm_home(parsed)
}

violation_reason(parsed, _) := "Dangerous command blocked: recursive deletion of critical system path" if {
	is_rm_critical_path(parsed)
}

violation_reason(parsed, _) := "Dangerous command blocked: dd writing to disk device" if {
	is_dd_to_device(parsed)
}

violation_reason(_, command) := "Dangerous command blocked: fork bomb pattern detected" if {
	is_fork_bomb(command)
}

violation_reason(parsed, _) := "Dangerous command blocked: mkfs on disk device" if {
	is_mkfs_device(parsed)
}
