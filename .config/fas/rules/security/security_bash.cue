package security

import (
	"list"

	"github.com/srnnkls/fas/cue/bash"
	"github.com/srnnkls/fas/cue/flag"
	"github.com/srnnkls/fas/cue/hook"
	"github.com/srnnkls/fas/cue/tool"
)

git_no_verify: {
	when: hook.#PreToolUse & tool.#Bash & {
		tool_input: command: =~"(?i)\\bgit\\b[^\\n]*\\b(commit|push|merge)\\b[^\\n]*--no-verify\\b"
	}
	then: deny: {
		rule_id:  "git-no-verify"
		reason:   "git --no-verify is not permitted — commit/push hooks must run."
		severity: "HIGH"
	}
}

git_hook_disable: {
	when: hook.#PreToolUse & tool.#Bash & {
		tool_input: command: =~"(?i)(core\\.hookspath\\s+/dev/null|chmod\\b[^|;&]*\\.git/hooks|\\.git/hooks[^|;&]*\\b(rm|unlink|trash)\\b|\\b(rm|unlink|trash|mv)\\b[^|;&]*\\.git/hooks)"
	}
	then: deny: {
		rule_id:  "git-hook-disable"
		reason:   "Disabling or removing git hooks is not permitted."
		severity: "HIGH"
	}
}

rm_catastrophic: {
	when: {
		hook_event_name: "PreToolUse"
		tool_name:       "Bash"
		tool_input: command: =~"(?i)\\brm\\b"
		tool_input: parsed: {
			flags: list.MatchN(>0, =~"^--recursive(=|$)|^-recursive(=|$)|^-[friv]*r[friv]*$")
			targets: list.MatchN(>0, "/" | "~" | "$HOME" |
						=~"^(/home|/Users)/[^/]+/?$" |
						=~"^(/etc|/usr|/bin|/sbin|/boot|/lib|/lib64|/opt|/System|/private/etc)(/|$)" |
						(=~"^(/var|/private/var)(/|$)" & !~"^(/var|/private/var)/(tmp|folders)(/|$)"))
		}
	}
	then: deny: {
		rule_id:  "rm-catastrophic"
		reason:   "Recursive deletion of a root, home, or critical system path is blocked."
		severity: "CRITICAL"
	}
}

dd_to_device: {
	when: hook.#PreToolUse & tool.#Bash & {
		tool_input: command: =~"(?i)\\bdd\\b[^\\n]*\\bof=/dev/(sd|hd|nvme|vd|xvd|disk|rdisk)[a-z0-9]*"
	}
	then: deny: {
		rule_id:  "dd-to-device"
		reason:   "dd writing directly to a disk device is blocked."
		severity: "CRITICAL"
	}
}

fork_bomb: {
	when: hook.#PreToolUse & tool.#Bash & {
		tool_input: command: =~":\\(\\)\\s*\\{[^}]*:\\s*\\|[^}]*:[^}]*&[^}]*\\}"
	}
	then: deny: {
		rule_id:  "fork-bomb"
		reason:   "Fork bomb pattern detected."
		severity: "CRITICAL"
	}
}

mkfs_device: {
	when: hook.#PreToolUse & tool.#Bash & {
		tool_input: command: =~"(?i)\\bmkfs(\\.[a-z0-9]+)?\\b[^\\n]*\\s/dev/"
	}
	then: deny: {
		rule_id:  "mkfs-device"
		reason:   "mkfs on a disk device is blocked."
		severity: "CRITICAL"
	}
}

git_add_secret: {
	_dotenv:     "(?i)(^|/)\\.env($|\\.)"
	_credential: "(?i)credentials|credential\\.json"
	_sshKey:     "(?i)(^|/)id_(rsa|dsa|ecdsa|ed25519)($|\\.)"
	_pemOrKey:   "(?i)\\.(pem|key)$"
	_secretBlob: "(?i)(secret|token)[^/]*\\.(json|ya?ml|txt)$"
	_apiKey:     "(?i)api_?key"

	when: hook.#PreToolUse & tool.#Bash & (bash.#subcommand & {#of: "git", #name: "add"}) & {
		tool_input: parsed: targets: list.MatchN(>0, =~_dotenv | =~_credential | =~_sshKey | =~_pemOrKey | =~_secretBlob | =~_apiKey)
	}
	then: deny: {
		rule_id:  "git-add-secret"
		reason:   "Refusing to stage a likely secret (.env / credentials / private key / token). Add it to .gitignore or use a secret manager."
		severity: "HIGH"
	}
}

git_add_all: {
	when: hook.#PreToolUse & tool.#Bash &
		(bash.#subcommand & {#of: "git", #name: "add"}) &
		(flag.#hasOption & {#spellings: ["-A", "--all"]})
	then: deny: {
		rule_id:  "git-add-all"
		reason:   "git add -A / --all is not permitted — stage specific paths so unintended files don't get committed."
		severity: "MEDIUM"
	}
}
