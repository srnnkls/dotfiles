# Codex writes project trust, notices, TUI state and hook trust into its config.toml.
/^\[/ { skip = ($0 ~ /^\[(projects|notice|tui|hooks\.state)[].]/) }
!skip
