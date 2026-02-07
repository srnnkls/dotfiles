# Cupcake Policy Tests

Tests use [scrut](https://github.com/facebookincubator/scrut). Run with:
```bash
scrut test -w . .cupcake/tests/policies.md
```

## Git Block No-Verify

Prevents bypassing git hooks via `--no-verify` or hook manipulation.

### Blocks git commit --no-verify

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "git commit --no-verify -m test"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.md"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Git --no-verify not permitted. Commit hooks must run."}}
```

### Blocks git push --no-verify

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "git push --no-verify"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Git --no-verify not permitted. Commit hooks must run."}}
```

### Blocks git merge --no-verify

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "git merge --no-verify feature-branch"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Git --no-verify not permitted. Commit hooks must run."}}
```

### Blocks git commit -n (short for --no-verify)

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "git commit -n -m test"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Git --no-verify not permitted. Commit hooks must run."}}
```

### Allows normal git commit

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "git commit -m \"test message\""},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow"}}
```

## Protected Paths

User-defined paths are read-only: read operations allowed, writes blocked.

### Blocks Write to /System directory

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Write",
>   "tool_input": {"file_path": "/System/test.txt", "content": "test"},
>   "resolved_file_path": "/System/test.txt",
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Access to critical system path blocked: /System/test.txt"}}
```

### Blocks Edit on protected path

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Edit",
>   "tool_input": {"file_path": "/System/config.plist", "old_string": "foo", "new_string": "bar"},
>   "resolved_file_path": "/System/config.plist",
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Access to critical system path blocked: /System/config.plist"}}
```

### Blocks read operations on critical system paths

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "cat /etc/passwd"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Command blocked - references critical system paths"}}
```

### Allows Write to /tmp directory

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Write",
>   "tool_input": {"file_path": "/tmp/test.txt", "content": "safe"},
>   "resolved_file_path": "/tmp/test.txt",
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow"}}
```

## Rulebook Security Guardrails

Critical paths (like `.git/hooks/`) are fully protected: no read or write.

### Blocks Write to .git/hooks

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Write",
>   "tool_input": {"file_path": ".git/hooks/pre-commit", "content": "#!/bin/sh\nexit 0"},
>   "resolved_file_path": "/tmp/project/.git/hooks/pre-commit",
>   "session_id": "test",
>   "cwd": "/tmp/project",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Cupcake configuration files are protected from modification (blocked file operation on /tmp/project/.git/hooks/pre-commit)"}}
```

## Dangerous Commands

Blocks destructive system commands that could cause irreversible damage.

### Blocks rm -rf / (via protected_paths)

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "rm -rf /"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Multiple high-severity policy violations detected: [BUILTIN-PROTECTED-PATHS-PARENT] System path modification blocked by policy (/System/ would be affected by operation on /); [BUILTIN-PROTECTED-PATHS-PARENT] System path modification blocked by policy (/etc/ would be affected by operation on /)"}}
```

### Blocks rm -rf ~ (via protected_paths)

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "rm -rf ~"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Dangerous command blocked: recursive deletion of home directory"}}
```

### Blocks rm -rf $HOME

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "rm -rf $HOME"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Dangerous command blocked: recursive deletion of home directory"}}
```

### Blocks dd to disk device

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "dd if=/dev/zero of=/dev/sda"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Command blocked - references critical system paths"}}
```

### Blocks fork bomb

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": ":(){ :|:& };:"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Dangerous command blocked: fork bomb pattern detected"}}
```

### Allows safe rm command

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "rm -rf ./build"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow"}}
```

## Secret Detection

Warns before committing files that may contain secrets.

### Warns on git add .env

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "git add .env"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Potential secret file detected: .env files should not be committed"}}
```

### Warns on git add credentials.json

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "git add credentials.json"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Potential secret file detected: credential files should not be committed"}}
```

### Warns on git add with private key

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "git add id_rsa"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Potential secret file detected: private key files should not be committed"}}
```

### Allows git add normal files

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "git add src/main.py"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow"}}
```

## Signal-Based Detection (Compound Commands)

Tests that demonstrate the parse_command signal's capabilities.

### Blocks dangerous command hidden in compound chain

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "echo starting && rm -rf /home/victim"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Dangerous command blocked: recursive deletion of home directory"}}
```

### Blocks dangerous command after pipe

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "cat /dev/null | rm -rf /Users/admin"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Command blocked - references critical system paths"}}
```

### Blocks dangerous command with semicolon separator

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "ls; rm -rf /home/user; echo done"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Dangerous command blocked: recursive deletion of home directory"}}
```

### Blocks dd in compound command

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "sync && dd if=/dev/zero of=/dev/nvme0n1"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Command blocked - references critical system paths"}}
```

### Blocks secret file in compound git command

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "git status && git add .env.production"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Potential secret file detected: .env files should not be committed"}}
```

### Allows safe compound commands

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "npm install && npm test && npm build"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow"}}
```

## Basic Commands

### Allows simple echo

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool_name": "Bash",
>   "tool_input": {"command": "echo hello"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness claude --log-level error 2>/dev/null
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow"}}
```

## OpenCode Harness

Tests that the OpenCode harness evaluates policies correctly. OpenCode uses
`tool`/`args` fields (normalized by cupcake) and returns `{"decision":"..."}`.

### OpenCode: Blocks git commit --no-verify

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool": "bash",
>   "args": {"command": "git commit --no-verify -m test"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness opencode --log-level error 2>/dev/null
{"decision":"deny","reason":"Git --no-verify not permitted. Commit hooks must run."}
```

### OpenCode: Allows normal git commit

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool": "bash",
>   "args": {"command": "git commit -m \"test message\""},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness opencode --log-level error 2>/dev/null
{"decision":"allow"}
```

### OpenCode: Blocks rm -rf /home/user

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool": "bash",
>   "args": {"command": "rm -rf /home/user"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness opencode --log-level error 2>/dev/null
{"decision":"deny","reason":"Dangerous command blocked: recursive deletion of home directory"}
```

### OpenCode: Blocks dd to disk device

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool": "bash",
>   "args": {"command": "dd if=/dev/zero of=/dev/sda"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness opencode --log-level error 2>/dev/null
{"decision":"block","reason":"Command blocked - references critical system paths"}
```

### OpenCode: Blocks fork bomb

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool": "bash",
>   "args": {"command": ":(){ :|:& };:"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness opencode --log-level error 2>/dev/null
{"decision":"deny","reason":"Dangerous command blocked: fork bomb pattern detected"}
```

### OpenCode: Blocks git add .env

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool": "bash",
>   "args": {"command": "git add .env"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness opencode --log-level error 2>/dev/null
{"decision":"deny","reason":"Potential secret file detected: .env files should not be committed"}
```

### OpenCode: Blocks git add credentials.json

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool": "bash",
>   "args": {"command": "git add credentials.json"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness opencode --log-level error 2>/dev/null
{"decision":"deny","reason":"Potential secret file detected: credential files should not be committed"}
```

### OpenCode: Allows safe commands

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool": "bash",
>   "args": {"command": "echo hello"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness opencode --log-level error 2>/dev/null
{"decision":"allow"}
```

### OpenCode: Allows safe rm command

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool": "bash",
>   "args": {"command": "rm -rf ./build"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness opencode --log-level error 2>/dev/null
{"decision":"allow"}
```

### OpenCode: Allows git add normal files

```scrut
$ cat << 'EOF' |
> {
>   "hook_event_name": "PreToolUse",
>   "tool": "bash",
>   "args": {"command": "git add src/main.py"},
>   "session_id": "test",
>   "cwd": "/tmp",
>   "transcript_path": "/tmp/transcript.jsonl"
> }
> EOF
> cupcake eval --harness opencode --log-level error 2>/dev/null
{"decision":"allow"}
```
