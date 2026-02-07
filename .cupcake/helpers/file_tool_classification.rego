# METADATA
# scope: package
# description: Tool name sets and file extension extraction for policy routing
package cupcake.helpers.file_tool_classification

import rego.v1

file_extension(path) := ext if {
	parts := split(path, ".")
	count(parts) > 1
	ext := parts[count(parts) - 1]
}

file_extension(path) := "" if {
	parts := split(path, ".")
	count(parts) <= 1
}

single_file_tools := {"Edit", "Write", "NotebookEdit"}

editing_tools := {"Edit", "Write", "MultiEdit", "NotebookEdit"}
