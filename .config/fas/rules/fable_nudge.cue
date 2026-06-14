package rules

import "github.com/srnnkls/fas/cue/hook"

// Push the driver toward Claude Fable's parallel/async sub-agent delegation —
// the one Fable strength where this user's Opus transcripts measurably lag AND
// a precise hook trigger exists. Per the anax store: vs Fable, Opus 4.8 spawns
// fewer sub-agents (Agent 2.6% of tool calls vs 3.7%) and parallelises less
// (18% of tool-bearing turns issue >=2 calls vs 42%). These two fire at the
// spawn boundary — before, to batch; after, to not block.
//
// The full act/don't-narrate/lead-with-outcome profile lives in CLAUDE.md; the
// concise per-turn reinforcement below keeps its core salient instead of buried
// in a long doc. No sharper per-event trigger exists for output style.
//
// GAP: hook payloads carry no model id, so these can't be scoped to Opus; they
// fire for whichever model drives (on Fable, redundant). Tracked in
// ~/projects/fas/scopes.

fable_lead_with_outcome: {
	when: hook.#UserPromptSubmit
	then: inject: {
		rule_id:  "fable-lead-with-outcome"
		channel:  "agent"
		priority: 40
		text:     "Be proactive, lead with the outcome: act once you have enough (recommend, don't survey options you won't take); skip \"Let me…/I'll…\" narration before tool calls; first sentence = what happened or what you found, detail after. When the user is only asking or thinking aloud, give your assessment and stop. (Full profile: CLAUDE.md.)"
	}
}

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

// Fable fans research out in parallel and pulls from the web far more than Opus
// (anax store: WebFetch 1.6% of Fable tool calls vs ~0.1% for Opus 4.8). Nudge
// the same shape at the moment a web call is made.
fable_parallel_research: {
	when: hook.#PreToolUse & {tool_name: "WebSearch" | "WebFetch"}
	then: inject: {
		rule_id:  "fable-parallel-research"
		channel:  "agent"
		priority: 40
		text:     "If you have several queries or URLs, issue them as parallel WebSearch/WebFetch calls in THIS message rather than one at a time."
	}
}
