# METADATA
# scope: package
# title: Skill Suggestions
# custom:
#   routing:
#     required_events: ["UserPromptSubmit"]
package cupcake.policies.opencode.skill_suggestions

import data.cupcake.helpers.skill_suggestion_keywords as sk
import rego.v1

# Shared keyword suggestions
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	some s in sk.shared
	some kw in s.keywords
	contains(prompt, kw)
	msg := s.msg
}

# code-debug: intent patterns
add_context contains msg if {
	input.hook_event_name == "UserPromptSubmit"
	prompt := lower(input.prompt)
	regex.match(sk.debug_intent_pattern, prompt)
	msg := sk.debug_intent_msg
}
