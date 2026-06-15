package rules

import (
	"list"

	"github.com/srnnkls/fas/cue/hook"
)

// Push the driver toward Claude Fable's operating profile — organised by MINDSET
// (how to approach the turn), WORKFLOW (how to structure the work), and ACTING
// (bias to execute and verify). Grounded in a transcript analysis of this user's
// sessions (anax store): vs Fable, Opus 4.8 narrates more and acts less, spawns
// fewer sub-agents (Agent 2.6% of tool calls vs 3.7%) and parallelises less
// (18% of tool-bearing turns issue >=2 calls vs 42%). The full prose profile
// lives in CLAUDE.md; these fire concise reinforcement at meaningful moments.
//
// GAP: hook payloads carry no model id, so these can't be scoped to Opus; they
// fire for whichever model drives (on Fable, redundant). Turn-end ACTING rules
// (recover an early stop) need a continuation lane fas lacks. Both tracked in
// ~/projects/fas/scopes/draft/continuation-and-model-matching.

// ---------------------------------------------------------------- MINDSET ----

fable_mindset: {
	when: hook.#UserPromptSubmit
	then: inject: {
		rule_id:  "fable-mindset"
		channel:  "agent"
		priority: 40
		text: """
			Operating mindset — be proactive and act. Once you have enough, act (recommend, don't survey options you won't take). Take the hardest part head-on rather than circling it. A long, multi-step turn is fine — don't stop early or hand back a plan you could execute. Lead with the outcome (first sentence = what happened / what you found). Ground every progress claim in a check that can fail — a test that ran, an artifact that exists in the right shape, a source actually read — not "it looks right." Before delivering, read your result as a skeptic: name its weakest part and fix it or flag it. When the user is only asking or thinking aloud, give your assessment and stop. (Full profile: CLAUDE.md.)
			"""
	}
}

// --------------------------------------------------------------- WORKFLOW ----

// Before spawning: parallelise. After spawning: don't block.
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

// ----------------------------------------------------------------- ACTING ----

// A plan exists with queued work and nothing in flight — the moment to execute,
// not to keep refining the list.
fable_execute_the_plan: {
	when: hook.#PostToolUse & {
		tool_name: "TodoWrite"
		tool_input: todos: list.MatchN(>0, {status: "pending", ...}) & list.MatchN(0, {status: "in_progress", ...})
	}
	then: inject: {
		rule_id:  "fable-execute-the-plan"
		channel:  "agent"
		priority: 40
		text:     "Plan captured — now execute. Start the first task immediately and dispatch independent ones as parallel sub-agents; don't keep refining the list before acting."
	}
}

// A command failed with diagnostic output — Fable's signature is to route around
// the obstacle (invent a workaround, build a probe, switch strategy) rather than
// stop or hand the failure back. stderr must be non-empty so a benign non-zero
// (e.g. grep with no match) doesn't trip it.
fable_workaround_on_failure: {
	when: hook.#PostToolUse & {
		tool_name: "Bash"
		tool_response: {exit_code: !=0, stderr: =~".+", ...}
	}
	then: inject: {
		rule_id:  "fable-workaround-on-failure"
		channel:  "agent"
		priority: 40
		text:     "That command failed — a blocked path isn't a dead end. Read the actual error, then route around it: adjust the command, use a different tool, or build a small scaffold (a script, a probe, a throwaway server) to get what you need. If the whole approach failed, find the real cause and switch strategy rather than retrying the same way. Report blocked or ask the user only after you've genuinely tried another route."
	}
}

// About to ask the user — Fable discovers what it wasn't given (reads the source,
// scripts a probe) instead of asking. Nudge that at the ask boundary; genuine
// decisions still belong to the user.
fable_discover_before_ask: {
	when: hook.#PreToolUse & {tool_name: "AskUserQuestion"}
	then: inject: {
		rule_id:  "fable-discover-before-ask"
		channel:  "agent"
		priority: 40
		text:     "Before asking, try to find the answer yourself — read the source, run a probe, or build a small script to surface what you need. Save the question for a genuine decision or something you truly cannot determine, not for a fact you could discover."
	}
}
