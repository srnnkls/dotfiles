# METADATA
# scope: package
# description: Path matching and read-command classification for dotter-managed deploy targets
package cupcake.helpers.dotter_path_matching

import data.cupcake.helpers.shell_analysis
import rego.v1

is_managed_path(path, managed) if {
	some managed_path in managed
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
	shell_analysis.has_verb(cmd, verb)
	not shell_analysis.has_output_redirect(cmd)
}
