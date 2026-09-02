package workflow

import (
	"github.com/srnnkls/fas/cue/hook"
	"github.com/srnnkls/fas/cue/tool"
	"github.com/srnnkls/fas/cue/bash"
)

// Scope batches must commit a refreshed checkpoint.yaml so `continue` can resume
// (~/projects/tropos/skills/implement/reference/checkpoint-format.md: "Commit
// checkpoint with batch"). fas is stateless — the commit payload carries no
// signal that a scope is active — so this fires on every successful commit and
// conditions the reminder on the scope half. The `!~ checkpoint` guard keeps it
// silent once the checkpoint is already part of the commit, so a real scope
// batch that staged its checkpoint never gets nagged.
//
// `& hook.#MainThread` keeps it off subagent commits: the scope checkpoint is
// the orchestrator's record, and an inject delivered to a subagent displaces
// the work it was dispatched to do.

scope_commit_checkpoint: {
	when: hook.#PostToolUse & hook.#MainThread & tool.#Bash & (bash.#subcommand & {#of: "git", #name: "commit"}) & {
		tool_input: command:  !~"(?i)checkpoint"
		tool_response: exit_code: 0
	}
	then: inject: {
		rule_id:  "scope-commit-checkpoint"
		channel:  "agent"
		priority: 55
		text:     "Commit landed. If this is a scope batch, refresh ./scopes/<state>/<name>/checkpoint.yaml — last_batch, last_commit, task done/pending, next_batch — and commit it so `continue` can resume from here. Skip if this commit isn't scope work."
	}
}
