package workflow

import (
	"github.com/srnnkls/fas/cue/hook"
	"github.com/srnnkls/fas/cue/tool"
)

_findingBar: """
	FINDING BAR (skills/review/reference/finding-bar.md):
	1. A finding names a REACHABLE TRIGGER and the WRONG OUTCOME it produces. Neither → not a finding. "Could be unsafe if" / "should also handle" / "consider hardening" are not triggers.
	2. Group by mechanism. Touching a state machine — publication, sealing, invalidation, recovery, verification — means enumerating its states and transitions FIRST, then reporting every defect in it as ONE finding. One transition per round buys a fix round per assertion.
	3. Suggestion = smallest change that removes the failure mode, at the shared root, not per caller. Needs new API surface, a new type, or a signature change → prefix `needs decision:` and describe the constraint; do not design it.
	4. Sufficiency: documented guarantees holding under representative falsifiers, with confirmed reachable failures fixed, is DONE. Further permutations, observability, telemetry precision, provenance formalism = deferred, not gate failures.
	5. Out of bounds: unreachable edge cases, hardening already-falsified checks, equivalent rewrites of conformant code, the design restated as a defect, label mismatches over a verifiably correct artifact, narrower variants of an already-fixed finding.
	6. Five verified findings beat forty candidates. A candidate that costs a verification round and dies is a net loss.
	"""

// -------------------------------------------------------- ROLE CONTRACTS ----

reviewer_finding_bar: {
	when: hook.#SubagentStart & {agent_type: "reviewer"}
	then: inject: {
		rule_id: "reviewer-finding-bar"
		channel: "agent"
		text:    _findingBar
	}
}

tester_sufficiency_contract: {
	when: hook.#SubagentStart & {agent_type: "tester"}
	then: inject: {
		rule_id: "tester-sufficiency"
		channel: "agent"
		text: """
			COVERAGE SUFFICIENCY: cover each documented guarantee with a small set of representative falsifiers — the cases that fail if the behavior is wrong. One discriminating test beats three overlapping ones.
			Do NOT sweep a permutation space (every syscall interleaving, every crash point, every input combination) unless the requirement names those cases; report a reachable uncovered permutation as a gap for the orchestrator instead of encoding the space.
			Every test must be able to fail. A test that only observes state — no oracle, no discrimination — is coverage theater; delete it.
			"""
	}
}

implementer_proportionality_contract: {
	when: hook.#SubagentStart & {agent_type: "implementer"}
	then: inject: {
		rule_id: "implementer-proportionality"
		channel: "agent"
		text: """
			FIX PROPORTIONALITY: the smallest change that removes the failure mode, at the shared root — one guard in the shared function, never one per caller.
			A fix needing a wrapper type, trait, public signature, or new API surface is a DESIGN DECISION: report it with the constraint that forces it and stop. Do not build it to close a finding.
			Satisfy the stated requirement. Extra observability, telemetry precision, or defensive layers the requirement does not name are out of scope even when they would make the code stronger.
			"""
	}
}

// ------------------------------------------------------ PROMPT AUTHORING ----

peer_prompt_missing_finding_bar: {
	when: hook.#PreToolUse & tool.#Write & {
		tool_input: file_path: =~"prompt\\.md$"
		tool_input: content:   =~"(?i)(you are the (general|architecture|compliance) reviewer|reviewer_report|test_review_report)"
		tool_input: content:   !~"(?i)finding bar"
	}
	then: inject: {
		rule_id:  "peer-prompt-missing-finding-bar"
		channel:  "agent"
		priority: 60
		text:     "This reviewer prompt has no FINDING BAR. Materialize skills/review/reference/finding-bar.md into it verbatim before dispatch — a prompt without it is what produces one-assertion-per-round refinement spirals. No reviewer prompt goes out without it."
	}
}

peer_reviewer_fanout: {
	when: hook.#PreToolUse & tool.#Bash & {
		tool_input: command: =~"peer[^\\n]*--agent[ \\t]+reviewer"
	}
	then: inject: {
		rule_id: "peer-reviewer-fanout-bar"
		channel: "agent"
		text:    "Before this fan-out: the prompt file must carry the finding bar verbatim (skills/review/reference/finding-bar.md), plus the materialized diff, requirements, and exact report schema. External high-effort reviewers produce refinement spirals without it."
	}
}

// ---------------------------------------------------------- FIX DISPATCH ----

fix_round_convergence: {
	when: hook.#PreToolUse & {
		tool_name: "Task" | "Agent"
		tool_input: description: =~"(?i)\\b(fix|address|resolve|remediate)\\b[^\\n]*\\b(finding|findings|issue|issues|review|feedback|comment|comments)\\b"
	}
	then: inject: {
		rule_id:  "fix-round-convergence"
		channel:  "agent"
		priority: 60
		text: """
			TRIAGE BEFORE DISPATCH (skills/review/reference/synthesis.md §4.5–4.6):
			- Batch by mechanism, not by assertion. Two findings on the same state machine → sweep the machine and fix the set together; never open a round on the first one.
			- Two fix rounds per subject. A third opens only for a verified failure in a component no prior round examined — otherwise stop, record survivors as residual, and report to the user.
			- A finding whose suggestion reads `needs decision:` never goes to a fix agent. Surface it with its constraint.
			- Findings that failed triage are residual, not work.
			"""
	}
}

// ------------------------------------------------------- TEST SWEEP GUARD ----

exhaustive_test_sweep: {
	when: hook.#PreToolUse & (tool.#Edit | tool.#Write) & {
		tool_input: file_path: =~"(^|/)(tests?|spec)/|(^|/)test_[^/]*\\.[a-z]+$|_test\\.[a-z]+$|\\.(test|spec)\\.[a-z]+$"
		tool_input: {
			new_string?: =~"(?i)(itertools\\.(product|permutations|combinations)|all_(combinations|permutations)|every (possible |single )?(crash|syscall|interleaving|permutation|transition)|exhaustiv)"
			content?:    =~"(?i)(itertools\\.(product|permutations|combinations)|all_(combinations|permutations)|every (possible |single )?(crash|syscall|interleaving|permutation|transition)|exhaustiv)"
		}
	}
	then: inject: {
		rule_id: "exhaustive-test-sweep"
		channel: "agent"
		text:    "This test looks like a permutation sweep. Unless the requirement names those cases, cover the guarantee with a small set of REPRESENTATIVE FALSIFIERS instead — the cases that fail if the behavior is wrong. Exhaustive enumeration of an input, syscall, or interleaving space is deferred hardening, not scope. A reachable uncovered case is a gap to report, not a matrix to encode."
	}
}
