# METADATA
# scope: package
# title: LSP Tools Preference Hint
# custom:
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Grep", "Bash"]
package cupcake.policies.claude.lsp_preference_hint

import rego.v1

# Hint when using Grep tool: prefer LSP findReferences/findSymbol
add_context contains msg if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Grep"
	msg := "HINT: LSP tools available. Prefer `mcp__lsp-mcp__findSymbol` or `mcp__lsp-mcp__findReferences` over Grep for symbol/definition searches."
}

# Hint when using Bash with grep/rg commands
add_context contains msg if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	command := input.tool_input.command
	regex.match(`\b(grep|rg)\b`, command)
	msg := "HINT: LSP tools available. Prefer `mcp__lsp-mcp__findSymbol` or `mcp__lsp-mcp__findReferences` over grep/rg for symbol/definition searches."
}
