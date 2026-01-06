# METADATA
# scope: package
# title: Secret Detection - Builtin Policy
# authors: ["Cupcake Builtins"]
# custom:
#   severity: HIGH
#   id: BUILTIN-SECRET-DETECTION
#   routing:
#     required_events: ["PreToolUse"]
#     required_tools: ["Bash"]
#     required_signals: ["parsed_command"]
package cupcake.policies.claude.secret_detection

import rego.v1

deny contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	is_git_add
	reason := secret_file_reason
	decision := {
		"rule_id": "BUILTIN-SECRET-DETECTION",
		"reason": reason,
		"severity": "HIGH",
	}
}

parsed := input.signals.parsed_command

is_git_add if {
	some cmd in parsed.commands
	cmd.program == "git"
	"add" in cmd.args
}

git_add_files[file] if {
	some cmd in parsed.commands
	cmd.program == "git"
	"add" in cmd.args
	some i, arg in cmd.args
	i > 0
	arg != "add"
	not startswith(arg, "-")
	file := lower(arg)
}

secret_file_reason := "Potential secret file detected: .env files should not be committed" if {
	has_env_file
}

secret_file_reason := "Potential secret file detected: credential files should not be committed" if {
	has_credential_file
}

secret_file_reason := "Potential secret file detected: private key files should not be committed" if {
	has_private_key_file
}

secret_file_reason := "Potential secret file detected: secret/token files should not be committed" if {
	has_secret_file
}

# .env files
has_env_file if {
	some file
	git_add_files[file]
	is_env_file(file)
}

is_env_file(file) if regex.match(`(^|/)\.env($|\.|/)`, file)

is_env_file(file) if regex.match(`\.env\.(local|development|production|test|staging)$`, file)

# Credential files
has_credential_file if {
	some file
	git_add_files[file]
	is_credential_file(file)
}

is_credential_file(file) if contains(file, "credentials")

is_credential_file(file) if endswith(file, "credential.json")

is_credential_file(file) if {
	regex.match(`(service.?account|gcp|aws).*(key|cred).*\.json$`, file)
}

# Private keys
has_private_key_file if {
	some file
	git_add_files[file]
	is_private_key_file(file)
}

is_private_key_file(file) if regex.match(`id_(rsa|dsa|ecdsa|ed25519)$`, file)

is_private_key_file(file) if endswith(file, ".pem")

is_private_key_file(file) if endswith(file, ".key")

# Secret/token files
has_secret_file if {
	some file
	git_add_files[file]
	is_secret_file(file)
}

is_secret_file(file) if {
	contains(file, "secret")
	regex.match(`\.(json|yaml|yml|txt)$`, file)
}

is_secret_file(file) if {
	contains(file, "token")
	regex.match(`\.(json|yaml|yml|txt)$`, file)
}

is_secret_file(file) if contains(file, "api_key")

is_secret_file(file) if contains(file, "apikey")
