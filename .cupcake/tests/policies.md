# Cupcake Policy Tests

## Git Block No-Verify

### Blocks git commit --no-verify

```scrut
$ echo '{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"git commit --no-verify -m test"},"session_id":"test","cwd":"/tmp","transcript_path":"/tmp/transcript.md"}' | cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Git --no-verify not permitted. Commit hooks must run."}}
```

### Blocks git push --no-verify

```scrut
$ echo '{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"git push --no-verify"},"session_id":"test","cwd":"/tmp","transcript_path":"/tmp/transcript.md"}' | cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Git --no-verify not permitted. Commit hooks must run."}}
```

### Allows normal git commit

```scrut
$ echo '{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"git commit -m \"test message\""},"session_id":"test","cwd":"/tmp","transcript_path":"/tmp/transcript.md"}' | cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow"}}
```

## Protected Paths

### Blocks write to System directory

```scrut
$ cupcake eval --harness claude --log-level error 2>/dev/null < .cupcake/tests/test-events/write-system.json
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"System path modification blocked by policy (/System/test.txt)"}}
```

### Allows write to tmp directory

```scrut
$ echo '{"hook_event_name":"PreToolUse","tool_name":"Write","tool_input":{"file_path":"/tmp/test.txt","content":"safe"},"resolved_file_path":"/tmp/test.txt","session_id":"test","cwd":"/tmp","transcript_path":"/tmp/transcript.md"}' | cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow"}}
```

## Basic Commands

### Allows simple echo

```scrut
$ echo '{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"echo hello"},"session_id":"test","cwd":"/tmp","transcript_path":"/tmp/transcript.md"}' | cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow"}}
```
