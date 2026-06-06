package rules

import (
	"list"

	"github.com/srnnkls/fas/cue/hook"
)

task_next_after_tester: {
	when: hook.#PostToolUse & {tool_name: "Task", tool_input: subagent_type: "task-tester"}
	then: inject: {rule_id: "task-next-tester", channel: "agent", text: "NEXT PHASE: Dispatch task-implementer. Ensure the subagent invokes `/code-implement` and reads loqui guidelines for the language."}
}

task_next_after_implementer: {
	when: hook.#PostToolUse & {tool_name: "Task", tool_input: subagent_type: "task-implementer"}
	then: inject: {rule_id: "task-next-implementer", channel: "agent", text: "NEXT PHASE: Dispatch task-reviewer. Ensure the subagent invokes `/code-review` for review methodology."}
}

task_next_after_reviewer: {
	when: hook.#PostToolUse & {tool_name: "Task", tool_input: subagent_type: "task-reviewer"}
	then: inject: {rule_id: "task-next-reviewer", channel: "agent", text: "BATCH COMPLETE: Synthesize review feedback, fix critical/high issues, then commit and proceed to the next batch."}
}

task_reviewer_dispatch: {
	when: hook.#PreToolUse & {tool_name: "Task", tool_input: subagent_type: "task-reviewer"}
	then: inject: {rule_id: "task-reviewer-dispatch", channel: "agent", text: "Reviewers run in parallel: read validation.yaml review_config and dispatch each reviewer in the same message via Bash(run_in_background=true)."}
}

todo_all_completed: {
	when: hook.#PostToolUse & {
		tool_name: "TodoWrite"
		tool_input: todos: list.MatchN(>0, {status: "completed", ...}) & list.MatchN(0, {status: !="completed", ...})
	}
	then: inject: {rule_id: "todo-all-completed", channel: "agent", text: "All tasks completed. Consider using `scope done` to archive the scope."}
}

todo_some_completed: {
	when: hook.#PostToolUse & {
		tool_name: "TodoWrite"
		tool_input: todos: list.MatchN(>0, {status: "completed", ...}) & list.MatchN(>0, {status: !="completed", ...})
	}
	then: inject: {rule_id: "todo-some-completed", channel: "agent", text: "Task completed. Consider using `scope update` to sync task status."}
}
