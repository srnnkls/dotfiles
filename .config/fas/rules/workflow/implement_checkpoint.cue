package workflow

import (
	"github.com/srnnkls/fas/cue/hook"
	"github.com/srnnkls/fas/cue/tool"
	"github.com/srnnkls/fas/cue/bash"
)

// The write points these rules guard are pinned by
// ~/projects/tropos/skills/implement/reference/checkpoint-format.md.
//
// fas has no state and no filesystem access, so it cannot see whether the write
// happened; the rules fire on shape alone. The subagent types and
// `peer --agent <role>` exist only inside this pipeline, which is what keeps
// them off unrelated work.
//
// A PreToolUse inject rides along as additionalContext while the call still
// runs, so it lands beside the dispatch, not before it. checkpoint_brief_staged
// is the one that fires early enough to act on.

_mutatingRole:  "^(tester|implementer)(-|$)"
_peerMutating:  "--agent[= ]+(tester|implementer)\\b"
_peerReviewing: "--agent[= ]+reviewer\\b"

_stageEntry: "Before this dispatch, checkpoint.yaml needs an `incomplete_stages` entry: batch, task, phase (tester|implementer|fix), agent alias, report_dir, `status: in_progress`, and pre-dispatch `git status --short` plus the relevant diff. Write it now if it isn't there — a stall past this point is unrecoverable without it."

_cursorEntry: "Before this review gate, set `phase_cursor` to the gate phase with `status: in_progress` and one entry per configured alias (test_review/targeted_review → `reports`; code_review/final_review → `roles`), each with its report_dir and `status: pending`. Preserve roles already completed."

// ------------------------------------------------------ BEFORE A DISPATCH ----

checkpoint_brief_staged: {
	when: hook.#PostToolUse & tool.#Write & {
		tool_input: file_path: =~"\\.peer/.*(tester|implementer|fix)[^/]*brief"
	}
	then: inject: {
		rule_id:  "checkpoint-brief-staged"
		channel:  "agent"
		priority: 75
		text:     "Brief staged — the dispatch is the next call. \(_stageEntry)"
	}
}

checkpoint_stage_before_mutating_dispatch: {
	when: hook.#PreToolUse & {
		tool_name: "Task" | "Agent"
		tool_input: subagent_type: =~_mutatingRole
	}
	then: inject: {
		rule_id:  "checkpoint-stage-before-mutating-dispatch"
		channel:  "agent"
		priority: 70
		text:     _stageEntry
	}
}

checkpoint_stage_before_mutating_peer: {
	when: hook.#PreToolUse & tool.#Bash & (bash.#command & {#name: "peer"}) & {
		tool_input: command: =~_peerMutating
	}
	then: inject: {
		rule_id:  "checkpoint-stage-before-mutating-peer"
		channel:  "agent"
		priority: 70
		text:     _stageEntry
	}
}

checkpoint_cursor_before_review_dispatch: {
	when: hook.#PreToolUse & {
		tool_name: "Task" | "Agent"
		tool_input: subagent_type: =~"^reviewer(-|$)"
	}
	then: inject: {
		rule_id:  "checkpoint-cursor-before-review-dispatch"
		channel:  "agent"
		priority: 70
		text:     _cursorEntry
	}
}

checkpoint_cursor_before_review_peer: {
	when: hook.#PreToolUse & tool.#Bash & (bash.#command & {#name: "peer"}) & {
		tool_input: command: =~_peerReviewing
	}
	then: inject: {
		rule_id:  "checkpoint-cursor-before-review-peer"
		channel:  "agent"
		priority: 70
		text:     _cursorEntry
	}
}

// ------------------------------------------------------- AFTER A DISPATCH ----

checkpoint_peer_launch_handle: {
	when: hook.#PostToolUse & tool.#Bash & (bash.#command & {#name: "peer"}) & {
		tool_input: command: =~"\(_peerMutating)|\(_peerReviewing)"
	}
	then: inject: {
		rule_id:  "checkpoint-peer-launch-handle"
		channel:  "agent"
		priority: 60
		text:     "Peer launched. Update its checkpoint entry with the launch metadata — task id, output file, report_dir — so a lost session can find the run instead of redispatching it."
	}
}
