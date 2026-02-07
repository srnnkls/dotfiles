# METADATA
# scope: package
# description: Word-boundary-aware verb matching and structural analysis for shell commands
package cupcake.helpers.shell_analysis

import rego.v1

has_verb(command, verb) if {
	pattern := concat("", ["(^|\\s)", verb, "(\\s|$)"])
	regex.match(pattern, command)
}

has_dangerous_verb(command, verb_set) if {
	some verb in verb_set
	has_verb(command, verb)
}

creates_symlink(command) if {
	has_verb(command, "ln")
	contains(command, "-s")
}

symlink_involves_path(command, protected_path) if {
	creates_symlink(command)
	contains(command, protected_path)
}

has_output_redirect(command) if {
	redirect_patterns := [
		`\s>\s`,
		`\s>>\s`,
		`\s\|\s`,
		`(^|\s)tee(\s|$)`,
	]
	some pattern in redirect_patterns
	regex.match(pattern, command)
}
