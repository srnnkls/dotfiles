package rules

import "github.com/srnnkls/fas/cue/hook"

// Push the driver toward Claude Fable's parallel/async sub-agent delegation —
// the one Fable strength where this user's Opus transcripts measurably lag AND
// a precise hook trigger exists. Per the anax store: vs Fable, Opus 4.8 spawns
// fewer sub-agents (Agent 2.6% of tool calls vs 3.7%) and parallelises less
// (18% of tool-bearing turns issue >=2 calls vs 42%). These two fire at the
// spawn boundary — before, to batch; after, to not block.
//
// The broader "act, don't narrate, lead with the outcome" steering has no
// meaningful per-event trigger and lives in CLAUDE.md, not here.
//
// GAP: hook payloads carry no model id, so these can't be scoped to Opus; they
// fire for whichever model drives (on Fable, redundant). Tracked in
// ~/projects/fas/scopes.

fable_parallel_dispatch: {
	when: hook.#PreToolUse & {tool_name: "Agent"}
	then: inject: {
		rule_id:  "fable-parallel-dispatch"
		channel:  "agent"
		priority: 40
		text:     "If other subtasks here are independent, dispatch them as additional Agent calls in THIS message so they run concurrently — don't spawn one, wait for it, then spawn the next."
	}
}

fable_delegate_async: {
	when: hook.#PostToolUse & {tool_name: "Agent" | "TaskCreate"}
	then: inject: {
		rule_id: "fable-delegate-async"
		channel: "agent"
		text:    "Sub-agent running — keep working on independent threads instead of blocking on its result. Intervene only if it goes off track or is missing context."
	}
}
