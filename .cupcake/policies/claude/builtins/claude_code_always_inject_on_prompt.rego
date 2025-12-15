# METADATA
# scope: package
# title: Always Inject On Prompt - Builtin Policy
# authors: ["Cupcake Builtins"]
# custom:
#   severity: LOW
#   id: BUILTIN-INJECT-PROMPT
#   routing:
#     required_events: ["UserPromptSubmit"]
package cupcake.policies.claude.builtins.claude_code_always_inject_on_prompt

import rego.v1

# Inject configured context on every user prompt
add_context contains decision if {
	input.hook_event_name == "UserPromptSubmit"
	count(all_contexts) > 0
	combined_context := concat("\n\n", all_contexts)
	decision := {
		"rule_id": "BUILTIN-INJECT-PROMPT",
		"context": combined_context,
		"severity": "LOW",
	}
}

default all_contexts := []

all_contexts := contexts if {
	signal_results := [value |
		some key, value in input.signals
		startswith(key, "__builtin_prompt_context_")
	]
	contexts := [ctx |
		some result in signal_results
		ctx := format_context(result)
	]
	count(contexts) > 0
}

format_context(value) := value if {
	is_string(value)
}

format_context(value) := json.marshal(value) if {
	not is_string(value)
}
