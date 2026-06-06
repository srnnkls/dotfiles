package rules

import (
	"github.com/srnnkls/fas/cue/hook"
	"github.com/srnnkls/fas/cue/tool"
)

loqui_hint: {
	when: hook.#PreToolUse & {
		tool_name: "Edit" | "Write" | "MultiEdit"
		tool_input: file_path: =~"\\.(py|go|rs|sh|bash)$"
	}
	then: inject: {
		rule_id: "loqui-hint"
		channel: "agent"
		text:    "HINT: Use `loqui` skill for language-specific coding guidelines and best practices."
	}
}

lsp_hint_grep_tool: {
	when: hook.#PreToolUse & {tool_name: "Grep"}
	then: inject: {
		rule_id: "lsp-hint"
		channel: "agent"
		text:    "HINT: LSP tools available. Prefer `mcp__lsp-mcp__findSymbol` / `mcp__lsp-mcp__findReferences` over Grep for symbol/definition searches."
	}
}

lsp_hint_bash_grep: {
	when: hook.#PreToolUse & tool.#Tool.Bash & {
		tool_input: command: =~"\\b(grep|rg)\\b"
	}
	then: inject: {
		rule_id: "lsp-hint"
		channel: "agent"
		text:    "HINT: LSP tools available. Prefer `mcp__lsp-mcp__findSymbol` / `mcp__lsp-mcp__findReferences` over grep/rg for symbol/definition searches."
	}
}

explore_map_empty_grep: {
	when: hook.#PostToolUse & {
		tool_name: "Grep"
		tool_response: numFiles: 0
	}
	then: inject: {
		rule_id: "explore-map-hint"
		channel: "agent"
		text:    "HINT: Use `gestalt map` to get a high-level overview of the codebase structure."
	}
}

explore_map_empty_glob: {
	when: hook.#PostToolUse & {
		tool_name: "Glob"
		tool_response: filenames: []
	}
	then: inject: {
		rule_id: "explore-map-hint"
		channel: "agent"
		text:    "HINT: Use `gestalt map` to get a high-level overview of the codebase structure."
	}
}
