# Local proxy

The installed build is commit `a301945` on `srnnkls/claude-code-proxy`'s
`feat/deepseek-aliases` branch. It adds opt-in Anthropic passthrough, direct
DeepSeek access, and config-defined DeepSeek model aliases on current upstream.

```sh
mise run claude-proxy:start    # start now and enable at login
mise run claude-proxy:stop     # graceful stop and disable at login
mise run claude-proxy:restart
mise run claude-proxy:status
mise run claude-proxy:monitor  # q or Ctrl-C detaches
```

The binary is `~/.local/bin/claude-code-proxy`. launchd owns the proxy; the
dashboard only reads its state. Logs live in
`~/.local/state/claude-code-proxy/service.log` and `proxy.log`.

Claude Code's user settings point to `http://127.0.0.1:18765`; run `claude`
normally while the service is running. Native Claude aliases route to Anthropic,
and explicit GPT/Kimi/etc. models route to their providers. Authentication stays
in the existing client/provider stores. No wrapper, terminal multiplexer or
dashboard is required to keep the proxy alive.

## DeepSeek credentials

launchd starts the proxy through `fnox --non-interactive`. The tracked
`fnox.toml` points at `op://Employee/DeepSeek/api_key`; the machine-local
`fnox.local.toml` holds its age-encrypted snapshot. Service startup reads only
the local snapshot and fails instead of prompting when it is unavailable.

Refresh the snapshot after changing the 1Password item:

```sh
fnox -c ~/.config/claude-code-proxy/fnox.toml sync \
  --provider age-local --local-file --force DEEPSEEK_API_KEY
mise run claude-proxy:restart
```

## Rebuild

```sh
cargo install --git https://github.com/srnnkls/claude-code-proxy \
  --rev a301945 --locked --root "$HOME/.local"
mise run claude-proxy:restart
```
