# Global agent smoke

Live smoke test of the global agent setup, outside any repository: each case
runs `claude -p` in scrut's tempdir with the user's own Claude and Codex homes,
makes it use one Tropos skill or subagent dispatch, and asserts on the tools it
called and the reply it printed. The cases run concurrently and a failing case
gets one retry. Needs a logged-in Claude; `mise run tropos:smoke` runs this
doc, and nothing runs it automatically.

## Start

```scrut
$ unset CLAUDE_CONFIG_DIR CODEX_HOME && source "$TESTDIR"/agents-smoke.sh && smoke_start herdr memex henia review implementer && echo started
started
```

## Skills

herdr gives the command for finding agents.

```scrut
$ smoke_verdict herdr
herdr ok
```

memex runs a search.

```scrut
$ smoke_verdict memex
memex ok
```

Henia serves a skill that is not installed.

```scrut
$ smoke_verdict henia
henia ok
```

Outside a project, review lists no provider for its criteria slot.

```scrut
$ smoke_verdict review
review ok
```

## Subagent dispatch

The implementer case builds a dispatch with the implement skill's dispatch
context script, dispatches the agent, and relays the first slot provider line
the agent read.

```scrut
$ smoke_verdict implementer
implementer ok
```

## Cleanup

```scrut
$ smoke_finish && echo clean
clean
```
