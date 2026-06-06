package rules

import "github.com/srnnkls/fas/cue/hook"

// Built-in subagents skip CLAUDE.md, so the global "orient with gestalt"
// mandate never reaches them. Inject it at start.

explore_gestalt_orient: {
	when: hook.#SubagentStart & hook.#Agent.Explore
	then: inject: {
		rule_id: "explore-gestalt-orient"
		channel: "agent"
		text: """
			Before exploring, run `gestalt map` to orient — call graph, clusters, hotspots, coupling.
			Then drill in with `gestalt callers <symbol>`, `gestalt callees <symbol>`, `gestalt refs <symbol>`.
			Use gestalt for structural understanding first, then grep/rg for targeted lookups.
			"""
	}
}

plan_gestalt_orient: {
	when: hook.#SubagentStart & hook.#Agent.Plan
	then: inject: {
		rule_id: "plan-gestalt-orient"
		channel: "agent"
		text: """
			Before designing a plan, run `gestalt analyze` for architecture — hotspots, seams, coupling — and `gestalt map` for navigation.
			Trace impact with `gestalt callers <symbol>` / `gestalt callees <symbol>` / `gestalt refs <symbol>` before committing to an approach.
			Ground the plan in the actual structure, then confirm specifics with grep/rg.
			"""
	}
}

general_gestalt_orient: {
	when: hook.#SubagentStart & hook.#Agent.GeneralPurpose
	then: inject: {
		rule_id: "general-gestalt-orient"
		channel: "agent"
		text: """
			Before starting, run `gestalt map` to orient — call graph, clusters, hotspots, coupling.
			Then drill in with `gestalt callers <symbol>`, `gestalt callees <symbol>`, `gestalt refs <symbol>`.
			Use gestalt for structural understanding first, then grep/rg for targeted lookups.
			"""
	}
}
