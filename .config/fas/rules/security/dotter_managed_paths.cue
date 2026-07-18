package security

import (
	"list"
	"strings"

	"github.com/srnnkls/fas/cue/hook"
	"github.com/srnnkls/fas/cue/tool"
)

// Deploy targets owned by dotter (source of truth: ~/dotfiles, see .dotter/global.toml).
// Edit the repo source and run `dotter deploy`, never the deployed copy: template targets
// are overwritten on the next deploy, and symlinked targets should be touched at source for
// clean git history. Keep this list in sync with .dotter/global.toml when packages change.
_dotterTargets: [
	".config/amethyst/amethyst.yml",
	".config/anax/config.toml",
	".config/fnox/config.toml",
	".config/fas/rules",
	".config/mise/config.toml",
	".config/zellij/config.kdl",
	".config/ripgrep/config",
	".config/opencode",
	".doom.d",
	".zshrc",
	".zshenv",
	".zfunc",
	".local/bin/emacsclient-server-edit",
	".claude/mise.toml",
	".claude/CLAUDE.md",
	".claude/settings.json",
	".claude/file-suggestion.sh",
	".claude/ripgreprc",
	".claude/keybindings.json",
	".claude/commands",
	".claude/agents",
	".claude/skills",
	".codex/config.toml",
	".pi/agent/extensions",
	".pi/agent/settings/pi-vertex.json",
	".pi/agent/fnox.toml",
	".pi/agent/agents",
	".pi/agent/skills",
	".pi/agent/AGENTS.md",
]

_dotterPathRe: "(~|\\$HOME|/Users/[^/]+|/home/[^/]+)/(" +
	strings.Join([for t in _dotterTargets {strings.Replace(t, ".", "\\.", -1)}], "|") +
	")(/|$)"

_dotterRe: "^" + _dotterPathRe

_dotterReason: "This path is managed by dotter — edit the source in ~/dotfiles and run `dotter deploy`, not the deployed copy."

dotter_managed_edit: {
	when: hook.#PreToolUse & {
		tool_name: "Edit" | "Write" | "NotebookEdit"
		tool_input: file_path: =~_dotterRe
	}
	then: deny: {
		rule_id:  "dotter-managed-path-edit"
		reason:   _dotterReason
		severity: "HIGH"
	}
}

dotter_managed_multiedit: {
	when: hook.#PreToolUse & {
		tool_name: "MultiEdit"
		tool_input: edits: list.MatchN(>0, {file_path: =~_dotterRe, ...})
	}
	then: deny: {
		rule_id:  "dotter-managed-path-multiedit"
		reason:   _dotterReason
		severity: "HIGH"
	}
}

_alwaysWrites: "\\b(rm|cp|mv|ln|dd|tee|install|truncate|chmod|chown|chgrp|mkdir|rmdir|touch|trash|rsync)\\b"
_inPlaceEdit: "\\b(sed|perl)\\b[^|;&]*\\s-[a-zA-Z]*i\\b"

_writeCommandRe: "(?i)(" + _alwaysWrites + "|" + _inPlaceEdit + ")"
_dotterRedirectRe: "^[0-9]*>>?" + _dotterPathRe

dotter_managed_bash_write: {
	when: hook.#PreToolUse & tool.#Bash & {
		tool_input: command: =~_writeCommandRe
		tool_input: parsed: targets: list.MatchN(>0, =~_dotterRe)
	}
	then: deny: {
		rule_id:  "dotter-managed-path-bash"
		reason:   _dotterReason
		severity: "HIGH"
	}
}

dotter_managed_bash_redirect: {
	when: hook.#PreToolUse & tool.#Bash & {
		tool_input: parsed: attributes: redirections: list.MatchN(>0, =~_dotterRedirectRe)
	}
	then: deny: {
		rule_id:  "dotter-managed-path-redirect"
		reason:   _dotterReason
		severity: "HIGH"
	}
}
