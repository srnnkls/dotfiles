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
package cupcake.policies.claude.secret_detection

import data.cupcake.helpers.commands
import rego.v1

deny contains decision if {
	input.hook_event_name == "PreToolUse"
	input.tool_name == "Bash"
	command := lower(input.tool_input.command)
	is_git_add(command)
	reason := secret_file_reason(command)
	decision := {
		"rule_id": "BUILTIN-SECRET-DETECTION",
		"reason": reason,
		"severity": "HIGH",
	}
}

is_git_add(cmd) if {
	commands.has_verb(cmd, "git")
	commands.has_verb(cmd, "add")
}

secret_file_reason(cmd) := "Potential secret file detected: .env files should not be committed" if {
	has_env_file(cmd)
}

secret_file_reason(cmd) := "Potential secret file detected: credential files should not be committed" if {
	has_credential_file(cmd)
}

secret_file_reason(cmd) := "Potential secret file detected: private key files should not be committed" if {
	has_private_key_file(cmd)
}

secret_file_reason(cmd) := "Potential secret file detected: secret/token files should not be committed" if {
	has_secret_file(cmd)
}

# .env files
has_env_file(cmd) if {
	regex.match(`(^|\s|/)\.env(\s|$|\.|\/)`, cmd)
}

has_env_file(cmd) if {
	regex.match(`\.env\.(local|development|production|test|staging)`, cmd)
}

# Credential files
has_credential_file(cmd) if {
	contains(cmd, "credentials")
}

has_credential_file(cmd) if {
	contains(cmd, "credential.json")
}

has_credential_file(cmd) if {
	regex.match(`(service.?account|gcp|aws).*(key|cred).*\.json`, cmd)
}

# Private keys
has_private_key_file(cmd) if {
	regex.match(`id_(rsa|dsa|ecdsa|ed25519)`, cmd)
}

has_private_key_file(cmd) if {
	regex.match(`.*\.pem$`, cmd)
}

has_private_key_file(cmd) if {
	regex.match(`.*\.key$`, cmd)
}

# Secret/token files
has_secret_file(cmd) if {
	contains(cmd, "secret")
	regex.match(`\.(json|yaml|yml|txt)`, cmd)
}

has_secret_file(cmd) if {
	contains(cmd, "token")
	regex.match(`\.(json|yaml|yml|txt)`, cmd)
}

has_secret_file(cmd) if {
	contains(cmd, "api_key")
}

has_secret_file(cmd) if {
	contains(cmd, "apikey")
}
