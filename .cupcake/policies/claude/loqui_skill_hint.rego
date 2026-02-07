# METADATA
# scope: package
# title: Loqui Skill Hint
# custom:
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Edit", "Write", "MultiEdit"]
package cupcake.policies.claude.loqui_skill_hint

import data.cupcake.helpers.file_tool_classification as files
import rego.v1

code_extensions := {"py", "go", "rs", "sh", "bash"}

add_context contains msg if {
	input.hook_event_name == "PreToolUse"
	input.tool_name in {"Edit", "Write", "MultiEdit"}
	file_path := input.tool_input.file_path
	ext := files.file_extension(file_path)
	ext in code_extensions
	msg := "HINT: Use `loqui` skill for language-specific coding guidelines and best practices."
}
