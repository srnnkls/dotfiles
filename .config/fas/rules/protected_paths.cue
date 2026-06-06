package rules

import (
	"list"

	"github.com/srnnkls/fas/cue/hook"
	"github.com/srnnkls/fas/cue/tool"
)

protected_edit: {
	when: hook.#PreToolUse & {
		tool_name: "Edit" | "Write" | "NotebookEdit"
		tool_input: file_path: =~"^(/etc|/System|/private/etc)(/|$)" | =~"(^|/)\\.ssh(/|$)"
	}
	then: deny: {
		rule_id:  "protected-path-edit"
		reason:   "This path is protected (system config or ~/.ssh) and cannot be modified."
		severity: "HIGH"
	}
}

protected_multiedit: {
	when: hook.#PreToolUse & {
		tool_name: "MultiEdit"
		tool_input: edits: list.MatchN(>0, {file_path: =~"^(/etc|/System|/private/etc)(/|$)" | =~"(^|/)\\.ssh(/|$)", ...})
	}
	then: deny: {
		rule_id:  "protected-path-multiedit"
		reason:   "This path is protected (system config or ~/.ssh) and cannot be modified."
		severity: "HIGH"
	}
}

protected_bash_write: {
	when: hook.#PreToolUse & tool.#Tool.Bash & {
		tool_input: command: =~"(?i)\\b(rm|cp|mv|ln|dd|tee|install|truncate|chmod|chown|chgrp|mkdir|rmdir|touch)\\b"
		tool_input: parsed: targets: list.MatchN(>0, =~"^(/etc|/System|/private/etc)(/|$)" | =~"(^|/)\\.ssh(/|$)")
	}
	then: deny: {
		rule_id:  "protected-path-bash"
		reason:   "Writing to a protected path (system config or ~/.ssh) is not permitted."
		severity: "HIGH"
	}
}

git_hooks_edit: {
	when: hook.#PreToolUse & {
		tool_name: "Edit" | "Write" | "MultiEdit" | "NotebookEdit"
		tool_input: file_path: =~"(^|/)\\.git/hooks(/|$)"
	}
	then: deny: {
		rule_id:  "git-hooks-edit"
		reason:   "Git hook files are protected from modification."
		severity: "HIGH"
	}
}
