# METADATA
# scope: package
# title: Git Block No-Verify - Builtin Policy
# authors: ["Cupcake Builtins"]
# custom:
#   severity: HIGH
#   id: BUILTIN-GIT-BLOCK-NO-VERIFY
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Bash"]
package cupcake.policies.builtins.git_block_no_verify

import data.cupcake.helpers.shell_analysis as commands
import rego.v1

deny contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	command := lower(input.tool_input.command)
	reason := violation_reason(command)
	decision := {
		"rule_id": "BUILTIN-GIT-BLOCK-NO-VERIFY",
		"reason": reason,
		"severity": "HIGH",
	}
}

violation_reason(cmd) := "Git --no-verify not permitted. Commit hooks must run." if {
	is_git_no_verify(cmd)
}

violation_reason(cmd) := "Disabling git hooks is not permitted." if {
	is_hook_disable(cmd)
}

is_git_no_verify(cmd) if {
	commands.has_verb(cmd, "git")
	commands.has_verb(cmd, "commit")
	contains(cmd, "--no-verify")
}

is_git_no_verify(cmd) if {
	commands.has_verb(cmd, "git")
	commands.has_verb(cmd, "commit")
	regex.match(`\s-[a-z]*n[a-z]*\s`, concat(" ", [cmd, " "]))
}

is_git_no_verify(cmd) if {
	commands.has_verb(cmd, "git")
	commands.has_verb(cmd, "push")
	contains(cmd, "--no-verify")
}

is_git_no_verify(cmd) if {
	commands.has_verb(cmd, "git")
	commands.has_verb(cmd, "merge")
	contains(cmd, "--no-verify")
}

is_hook_disable(cmd) if {
	commands.has_verb(cmd, "git")
	commands.has_verb(cmd, "config")
	contains(cmd, "core.hooksPath")
	contains(cmd, "/dev/null")
}

is_hook_disable(cmd) if {
	commands.has_verb(cmd, "chmod")
	regex.match(`\.git/hooks`, cmd)
	regex.match(`-x|-[0-9]*0[0-9]*`, cmd)
}

is_hook_disable(cmd) if {
	contains(cmd, ".git/hooks")
	removal_cmds := {"rm", "unlink", "trash"}
	commands.has_dangerous_verb(cmd, removal_cmds)
}

is_hook_disable(cmd) if {
	commands.has_verb(cmd, "mv")
	contains(cmd, ".git/hooks")
}
