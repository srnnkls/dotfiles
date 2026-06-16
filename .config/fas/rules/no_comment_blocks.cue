package rules

import (
	"list"

	"github.com/srnnkls/fas/cue/hook"
	"github.com/srnnkls/fas/cue/tool"
)

_slashFile: =~"\\.(go|rs|ts|tsx|js|jsx|mjs|cjs|c|h|cc|cpp|hpp|java)$"
_hashFile:  =~"\\.(py|sh|bash)$"

_slashBlock: =~"(?m)(^[ \\t]*//[^\\n]*\\n[ \\t]*//|/\\*\\*?[ \\t]*$)"
_hashBlock:  =~"(?m)^[ \\t]*#[^!\\n][^\\n]*\\n[ \\t]*#"

_injectComment: {
	rule_id: "comment-block"
	channel: "agent"
	text:    "STOP — delete this comment block. House style (AGENTS.md → Comments & Documentation) forbids comment blocks; the default answer is DELETE, not justify. Before you keep ANY of it, the burden is on you to pass all four, out loud: (1) name the exact category — hidden constraint / non-obvious invariant / workaround tied to a NAMED bug+issue / external quirk with a NAMED source; nothing else exists. (2) Show why a better NAME cannot carry it. (3) Show why a TEST cannot pin it. (4) Collapse what survives to ONE line — a block never survives as a block. Fail any step, or find yourself reaching for words like \"load-bearing\", \"subtle\", \"important to note\", \"for clarity\", or any defense of your own choices → that IS the leakage; delete the whole block now and fix the name. Restating WHAT the code does, walkthroughs, and process narration are auto-delete — do not even evaluate them."
}

slash_comment_block_edit: {
	when: hook.#PreToolUse & tool.#Edit & {
		tool_input: file_path:  _slashFile
		tool_input: new_string: _slashBlock
	}
	then: inject: _injectComment
}

slash_comment_block_write: {
	when: hook.#PreToolUse & tool.#Write & {
		tool_input: file_path: _slashFile
		tool_input: content:   _slashBlock
	}
	then: inject: _injectComment
}

slash_comment_block_multiedit: {
	when: hook.#PreToolUse & tool.#MultiEdit & {
		tool_input: file_path: _slashFile
		tool_input: edits: list.MatchN(>0, {new_string: _slashBlock, ...})
	}
	then: inject: _injectComment
}

hash_comment_block_edit: {
	when: hook.#PreToolUse & tool.#Edit & {
		tool_input: file_path:  _hashFile
		tool_input: new_string: _hashBlock
	}
	then: inject: _injectComment
}

hash_comment_block_write: {
	when: hook.#PreToolUse & tool.#Write & {
		tool_input: file_path: _hashFile
		tool_input: content:   _hashBlock
	}
	then: inject: _injectComment
}

hash_comment_block_multiedit: {
	when: hook.#PreToolUse & tool.#MultiEdit & {
		tool_input: file_path: _hashFile
		tool_input: edits: list.MatchN(>0, {new_string: _hashBlock, ...})
	}
	then: inject: _injectComment
}
