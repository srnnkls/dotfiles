package rules

import (
	"list"

	"github.com/srnnkls/fas/cue/hook"
	"github.com/srnnkls/fas/cue/tool"
)

// Read-protection: keep secret *material* out of the agent's context. Unlike the
// retired cupcake builtin, this matches secret-bearing basenames/extensions, not
// the substring "secret" anywhere in a path, and allowlists templates, public
// keys, and certs — so .env.example, id_rsa.pub, cert.pem, and source/docs that
// merely mention secrets read freely.

// Tier 1 — unambiguous secret material. High precision; an agent never needs the
// raw bytes. _neg allowlists templates and public halves.
_secretFile: _pos & _neg
_pos: =~#"(?i)(^|/)(\.env|[^/]*\.env)(\.[\w-]+)?$|(^|/)id_(rsa|dsa|ecdsa|ed25519)$|\.(key|p12|pfx|pkcs12|jks|keystore|ppk|p8)$|\.pem$|(^|/)(\.netrc|\.git-credentials|\.pgpass|\.pypirc)$|(^|/)\.aws/credentials$|(^|/)credentials\.json$"#
_neg: !~#"(?i)(\.(example|sample|samples|template|templ|tmpl|dist|defaults?)$|\.pub$|(^|/)([^/]*[-_.])?(cert|certificate|fullchain|chain|cacert|ca|ca[-_]bundle|bundle|public)\.pem$)"#

_readVerb: "cat" | "less" | "more" | "head" | "tail" | "bat" | "nl" | "tac" |
	"xxd" | "od" | "hexdump" | "strings" | "base64" | "cp" | "scp" | "rsync" |
	"grep" | "egrep" | "fgrep" | "rg" | "ag" | "awk" | "sed" | "sort" | "uniq"

_denySecret: {
	rule_id:  "read-secret-file"
	reason:   "Reading this file is blocked — it holds secret material (private key, .env, credential, or keystore). If you need a value from it, ask the user instead of pulling raw secrets into context."
	severity: "HIGH"
}

read_secret_file: {
	when: hook.#PreToolUse & {
		tool_name: "Read"
		tool_input: file_path: _secretFile
	}
	then: deny: _denySecret
}

grep_secret_path: {
	when: hook.#PreToolUse & {
		tool_name: "Grep"
		tool_input: path: _secretFile
	}
	then: deny: _denySecret
}

bash_read_secret_file: {
	when: hook.#PreToolUse & tool.#Tool.Bash & {
		tool_input: parsed: {
			commands: list.MatchN(>0, _readVerb)
			targets:  list.MatchN(>0, _secretFile)
		}
	}
	then: deny: _denySecret
}

// Tier 2 — keyword-in-name + structured-data extension. FP-prone (e.g.
// secrets-manager-config.yaml holds no secret), so ask to confirm rather than
// hard-block. Templates, fixtures, and tests are allowlisted out.
_probableSecret: _probPos & _probNeg
_probPos: =~#"(?i)(^|/)[^/]*(secrets?|credentials?|password|passwd|apikey|api[_-]?key|client[_-]?secret|access[_-]?token|auth[_-]?token|private[_-]?key)[^/]*\.(json|ya?ml|toml|ini|cfg|conf|properties)$"#
_probNeg: !~#"(?i)(example|sample|template|fixture|mock|dummy|fake|placeholder|schema|baseline|(^|/)tests?/|[_.-]tests?[_.-]|\.lock$)"#

read_probable_secret: {
	when: hook.#PreToolUse & {
		tool_name: "Read"
		tool_input: file_path: _probableSecret
	}
	then: ask: {
		rule_id:  "read-probable-secret"
		reason:   "This file name suggests it may hold secrets."
		question: "This file looks like it could contain credentials. Read it anyway?"
	}
}
