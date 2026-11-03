# shellcheck shell=bash

smoke_start() {
	export SMOKE_SCRATCH="$PWD"
	export SMOKE_MODEL="${SMOKE_MODEL:-haiku}"
	export SMOKE_LOGS="${SMOKE_LOGS:-$(mktemp -d "${TMPDIR:-/tmp}/agents-smoke.XXXXXX")}"
	local implement_skill
	implement_skill=$(henia ls --json | jq -r '.[] | select(.id | endswith(":implement")) | .path' | head -1)
	export SMOKE_DISPATCH_CONTEXT="${implement_skill%/SKILL.md}/scripts/dispatch-context"
	test -x "$SMOKE_DISPATCH_CONTEXT" || return 1

	echo 'Repository orientation omitted: smoke test.' >"$SMOKE_SCRATCH/map.md"
	echo 'MOCK tester report for a smoke test. No tests were written and none fail.' >"$SMOKE_SCRATCH/tester-report.md"
	echo 'MOCK diff for a smoke test. Nothing changed.' >"$SMOKE_SCRATCH/change.diff"
	local slot
	for slot in implement.approach; do
		cat >"$SMOKE_SCRATCH/requirements-$slot.md" <<EOF
SMOKE TEST of the dispatch path, not a real task. Do not run any command, read any other file or edit anything.
Reply with only the first line under the \`### $slot\` heading of the Slot providers in this dispatch context, verbatim, and stop.
EOF
	done

	local name
	for name in "$@"; do
		(
			status=failed
			if "case_$name"; then
				status=ok
			else
				mv "$SMOKE_SCRATCH/$name.json" "$SMOKE_SCRATCH/$name.1.json"
				"case_$name" && status=retried
			fi
			[ "$status" = ok ] || cp "$SMOKE_SCRATCH/$name".*json "$SMOKE_SCRATCH/$name.err" "$SMOKE_LOGS/" 2>/dev/null
			echo "$status" >"$SMOKE_SCRATCH/$name.status"
		) >/dev/null 2>&1 &
	done
}

smoke_verdict() {
	while [ ! -f "$SMOKE_SCRATCH/$1.status" ]; do sleep 2; done
	case $(cat "$SMOKE_SCRATCH/$1.status") in
	ok | retried) echo "$1 ok" ;;
	*) echo "$1 failed, transcripts in $SMOKE_LOGS" ;;
	esac
}

smoke_finish() {
	[ ! -d .tropos/peer/smoke ] || trash .tropos/peer/smoke
}

claude_case() {
	local name=$1 prompt=$2
	shift 2
	claude -p "$prompt" --model "$SMOKE_MODEL" --permission-mode dontAsk \
		--allowedTools "$@" --disallowedTools Edit Write NotebookEdit \
		--no-session-persistence --output-format stream-json --verbose \
		</dev/null >"$SMOKE_SCRATCH/$name.json" 2>"$SMOKE_SCRATCH/$name.err"
}

used() { jq -se --arg v "$2" "any(.[] | select(.type == \"assistant\") | .message.content[]? | select(.type == \"tool_use\"); $3)" "$SMOKE_SCRATCH/$1.json" >/dev/null; }
read_skill() { used "$1" "$2" '(.name == "Skill" and (.input.skill | sub("^.*:"; "")) == $v) or (.name == "Bash" and (.input.command | test("henia show \\S*" + $v)))'; }
ran() { used "$1" "$2" '.name == "Bash" and (.input.command | test($v))'; }
dispatched() { used "$1" "$2" '(.name == "Agent" or .name == "Task") and .input.subagent_type == $v'; }
said() { jq -r 'select(.type == "result") | .result' "$SMOKE_SCRATCH/$1.json" | grep -qF -- "$2"; }

dispatch_prompt() {
	local skill=$1 role=$2 slot=$3
	shift 3
	printf '%s' "Invoke the $skill skill. This is a smoke test of its dispatch path, not a real task: edit nothing. \
Build one $role dispatch with the skill's dispatch context script (the 'Dispatch context script' entry of the skill context): \
run \`peer path smoke $role\` and pass the printed directory as -d, then run the script as \
\`<script> $role -d <dir> -C . --domain typescript --repository-map $SMOKE_SCRATCH/map.md --requirements $SMOKE_SCRATCH/requirements-$slot.md $*\`. \
Dispatch the \`$role\` agent natively in the foreground (not in the background) with the prompt the skill prescribes for the printed prompt.md path, wait for it, then print only the agent's reply."
}

dispatch_case() {
	local name=$1 skill=$2 role=$3 slot=$4 expected=$5
	shift 5
	claude_case "$name" "$(dispatch_prompt "$skill" "$role" "$slot" "$@")" \
		Skill "Bash(henia show:*)" "Bash(henia preload:*)" "Bash(peer path:*)" "Bash($SMOKE_DISPATCH_CONTEXT:*)" "Agent($role)" Read &&
		read_skill "$name" "$skill" && ran "$name" dispatch-context && dispatched "$name" "$role" && said "$name" "$expected"
}

case_herdr() {
	claude_case herdr "Use the herdr skill. Print verbatim only the command it gives for finding agents, nothing else." \
		Skill "Bash(henia show:*)" &&
		read_skill herdr herdr && said herdr "herdr agent list --project"
}
case_memex() {
	claude_case memex "Use the memex skill to search past agent sessions for \"agents:check\" with one search limited to 1 result. Print only the session id found, or none." \
		Skill "Bash(henia show:*)" "Bash(memex:*)" &&
		read_skill memex memex && ran memex 'memex search'
}
case_henia() {
	claude_case henia "Use the henia skill to read the strict-tdd skill, which is not installed here. Print only its first Markdown heading line." \
		Skill "Bash(henia:*)" &&
		ran henia 'henia show' && said henia "# Strict TDD"
}
case_review() {
	claude_case review "Use the review skill. Review nothing. Print only the provider its context lists for the review.criteria slot." \
		Skill "Bash(henia show:*)" &&
		read_skill review review && said review "no provider"
}
case_implementer() {
	dispatch_case implementer implement implementer implement.approach "# Ponytail" \
		--task-id SMOKE --task-name smoke --tester-report "$SMOKE_SCRATCH/tester-report.md"
}
