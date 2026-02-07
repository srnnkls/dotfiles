# METADATA
# scope: package
# description: Detection of secret files (.env, credentials, private keys) in git add operations
package cupcake.helpers.secret_file_detection

import rego.v1

is_git_add(parsed) if {
	some cmd in parsed.commands
	cmd.program == "git"
	"add" in cmd.args
}

git_add_files(parsed) := {file |
	some cmd in parsed.commands
	cmd.program == "git"
	"add" in cmd.args
	some i, arg in cmd.args
	i > 0
	arg != "add"
	not startswith(arg, "-")
	file := lower(arg)
}

secret_file_reason(parsed) := "Potential secret file detected: .env files should not be committed" if {
	has_env_file(parsed)
}

secret_file_reason(parsed) := "Potential secret file detected: credential files should not be committed" if {
	has_credential_file(parsed)
}

secret_file_reason(parsed) := "Potential secret file detected: private key files should not be committed" if {
	has_private_key_file(parsed)
}

secret_file_reason(parsed) := "Potential secret file detected: secret/token files should not be committed" if {
	has_secret_file(parsed)
}

has_env_file(parsed) if {
	some file in git_add_files(parsed)
	is_env_file(file)
}

is_env_file(file) if regex.match(`(^|/)\.env($|\.|/)`, file)

is_env_file(file) if regex.match(`\.env\.(local|development|production|test|staging)$`, file)

has_credential_file(parsed) if {
	some file in git_add_files(parsed)
	is_credential_file(file)
}

is_credential_file(file) if contains(file, "credentials")

is_credential_file(file) if endswith(file, "credential.json")

is_credential_file(file) if {
	regex.match(`(service.?account|gcp|aws).*(key|cred).*\.json$`, file)
}

has_private_key_file(parsed) if {
	some file in git_add_files(parsed)
	is_private_key_file(file)
}

is_private_key_file(file) if regex.match(`id_(rsa|dsa|ecdsa|ed25519)$`, file)

is_private_key_file(file) if endswith(file, ".pem")

is_private_key_file(file) if endswith(file, ".key")

has_secret_file(parsed) if {
	some file in git_add_files(parsed)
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
