package rules

import (
	"list"

	"github.com/srnnkls/fas/cue/hook"
)

_slashFile: =~"\\.(go|rs|ts|tsx|js|jsx|mjs|cjs|c|h|cc|cpp|hpp|java)$"
_hashFile:  =~"\\.(py|sh|bash)$"

_slashBlock: =~"(?m)(^[ \\t]*//[^\\n]*\\n[ \\t]*//|/\\*\\*?[ \\t]*$)"
_hashBlock:  =~"(?m)^[ \\t]*#[^!\\n][^\\n]*\\n[ \\t]*#"

_injectCommentBlock: {
	rule_id: "comment-block"
	channel: "agent"
	text:    "HINT: A multi-line comment block was just written (AGENTS.md → Comments & Documentation). House style keeps comments sparse. Reconsider before proceeding: a comment earns its keep only when removing it would mislead a reader AND the rationale cannot live in a better name or a test. Restating WHAT the code does, walkthroughs, and self-narration never earn their keep — delete them. \"It's a subtle invariant\" is the usual disguise for leakage: rename or add a test first."
}

slash_comment_block_edit: {
	when: hook.#PreToolUse & {
		tool_name: "Edit"
		tool_input: file_path:  _slashFile
		tool_input: new_string: _slashBlock
	}
	then: inject: _injectCommentBlock
}

slash_comment_block_write: {
	when: hook.#PreToolUse & {
		tool_name: "Write"
		tool_input: file_path: _slashFile
		tool_input: content:   _slashBlock
	}
	then: inject: _injectCommentBlock
}

slash_comment_block_multiedit: {
	when: hook.#PreToolUse & {
		tool_name: "MultiEdit"
		tool_input: file_path: _slashFile
		tool_input: edits: list.MatchN(>0, {new_string: _slashBlock, ...})
	}
	then: inject: _injectCommentBlock
}

hash_comment_block_edit: {
	when: hook.#PreToolUse & {
		tool_name: "Edit"
		tool_input: file_path:  _hashFile
		tool_input: new_string: _hashBlock
	}
	then: inject: _injectCommentBlock
}

hash_comment_block_write: {
	when: hook.#PreToolUse & {
		tool_name: "Write"
		tool_input: file_path: _hashFile
		tool_input: content:   _hashBlock
	}
	then: inject: _injectCommentBlock
}

hash_comment_block_multiedit: {
	when: hook.#PreToolUse & {
		tool_name: "MultiEdit"
		tool_input: file_path: _hashFile
		tool_input: edits: list.MatchN(>0, {new_string: _hashBlock, ...})
	}
	then: inject: _injectCommentBlock
}
