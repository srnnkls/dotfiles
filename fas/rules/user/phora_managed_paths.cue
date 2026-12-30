package user

import (
	"list"
	"regexp"
	"strings"

	"github.com/srnnkls/fas/cue/bash"
	"github.com/srnnkls/fas/cue/flag"
	"github.com/srnnkls/fas/cue/hook"
	"github.com/srnnkls/fas/cue/tool"
)

_phoraTargets: [
	".config/amethyst/amethyst.yml",
	".config/app-icons",
	".config/bat/config",
	".config/claude-code-proxy/config.json",
	".config/claude-code-proxy/fnox.toml",
	".config/doom",
	".config/fas",
	".config/fnox/config.toml",
	".config/gh/config.yml",
	".config/ghostty",
	".config/git",
	".config/henia/config.toml",
	".config/henia/henia.lock",
	".config/henia/claude",
	".config/henia/harnesses",
	".config/herdr/config.toml",
	".config/karabiner/assets/complex_modifications",
	".config/linea",
	".config/mise",
	".config/peer",
	".config/ripgrep/config",
	".cargo/config.toml",
	".zshrc",
	".zshenv",
	".zprofile",
	".p10k.zsh",
	".zfunc",
	".local/bin/emacsclient-server-edit",
	".local/bin/emacs-server-up",
	".local/bin/e",
	".local/bin/ghostty-mode",
	".local/bin/ghostty-new-tab",
	".local/bin/herdr-focused-cwd",
	".local/bin/restore-app-icons",
	".local/wrappers/gh",
	".local/wrappers/hc",
	".local/bin/peer",
	".local/bin/issue",
	".claude/output-styles",
	".claude/rules",
	".claude/skills/hooks-test",
	".codex/config.toml",
	".codex/hooks.json",
	".codex/rules/henia.rules",
	".omp/agent/config.yml",
	".omp/agent/keybindings.yml",
]

_phoraPathRe: _homeRe + "/(" +
	strings.Join([for t in _phoraTargets {regexp.QuoteMeta(t)}], "|") +
	#")(/|"?$)"#

_phoraPath: =~("^" + _phoraPathRe)

_phoraRedirect: =~(_redirectOutRe + _phoraPathRe)

_denyPhora: {
	rule_id:  "phora-managed-path"
	reason:   "Deployed by phora: edit its source (mapped in ~/dotfiles/phora.local.toml), then `phora sync`."
	severity: "HIGH"
}

phora_managed_edit: {
	when: hook.#PreToolUse & (tool.#Edit | tool.#Write | tool.#NotebookEdit) & {
		tool_input: file_path: _phoraPath
	}
	then: deny: _denyPhora
}

phora_managed_multiedit: {
	when: hook.#PreToolUse & tool.#MultiEdit & {
		tool_input: edits: list.MatchN(>0, {file_path: _phoraPath, ...})
	}
	then: deny: _denyPhora
}

phora_managed_bash_write: {
	when: hook.#PreToolUse & tool.#Bash & (bash.#call & {
		#match: {
			command: "tee"
			targets: list.MatchN(>0, _phoraPath)
		} | (flag.#option & {
			command: "sed" | "perl"
			#spellings: ["-i", "--in-place"]
			targets: list.MatchN(>0, _phoraPath)
		}) | (_destWriter & {#path: _phoraPath})
	})
	then: deny: _denyPhora
}

phora_managed_bash_redirect: {
	when: hook.#PreToolUse & tool.#Bash & {
		tool_input: parsed: attributes: redirections: list.MatchN(>0, _phoraRedirect)
	}
	then: deny: _denyPhora
}
