package user

import (
	"github.com/srnnkls/fas/cue/bash"
	"github.com/srnnkls/fas/cue/hook"
	"github.com/srnnkls/fas/cue/tool"
)

gh_pr_merge: {
	when: hook.#PreToolUse & tool.#Bash & (bash.#call & {
		#match: bash.#argumentPair & {
			command: "gh"
			#first:  "pr"
			#second: "merge"
		}
	})
	then: deny: {
		rule_id:  "gh-pr-merge"
		reason:   "Merge through `gh-merge <pr> [gh pr merge flags]`, which merges only when CI is green."
		severity: "HIGH"
	}
}
