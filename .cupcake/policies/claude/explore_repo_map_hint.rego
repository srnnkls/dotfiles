# METADATA
# scope: package
# title: Explore Subagent Repo Map Hint
# custom:
#   routing:
#     required_events: ["PostToolUse"]
#     required_tools: ["Grep", "Glob"]
package cupcake.policies.claude.explore_repo_map_hint

import rego.v1

hint_msg := "HINT: Use `gestalt-repo-map` to get a high-level overview of the codebase structure."

# Rule 1: Broad/exploratory patterns (short, no path separators)
add_context contains hint_msg if {
	input.hook_event_name == "PostToolUse"
	input.tool_name in {"Grep", "Glob"}
	count(input.tool_input.pattern) < 20
	not contains(input.tool_input.pattern, "/")
}

# Rule 2: No results found - Grep
add_context contains hint_msg if {
	input.hook_event_name == "PostToolUse"
	input.tool_name == "Grep"
	input.tool_response.numFiles == 0
}

# Rule 3: No results found - Glob
add_context contains hint_msg if {
	input.hook_event_name == "PostToolUse"
	input.tool_name == "Glob"
	count(input.tool_response.filenames) == 0
}
