# METADATA
# scope: package
# title: System Aggregation Entrypoint for Hybrid Model
# authors: ["Cupcake Engine"]
# custom:
#   description: "Aggregates all decision verbs from policies into a DecisionSet"
#   routing:
#     required_events: []
#     required_tools: []
package cupcake.system

import rego.v1

# METADATA
# entrypoint: true
evaluate := {
	"halts": collect_verbs("halt"),
	"denials": collect_verbs("deny"),
	"blocks": collect_verbs("block"),
	"asks": collect_verbs("ask"),
	"modifications": collect_verbs("modify"),
	"add_context": collect_verbs("add_context"),
}

default collect_verbs(_) := []

collect_verbs(verb_name) := all_decisions if {
	verb_sets := [value |
		walk(data.cupcake.policies, [path, value])
		path[count(path) - 1] == verb_name
	]
	all_decisions := [decision |
		some verb_set in verb_sets
		some decision in verb_set
	]
}
