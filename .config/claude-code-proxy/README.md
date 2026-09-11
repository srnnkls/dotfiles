# Local proxy

The installed build combines upstream PRs [#133](https://github.com/raine/claude-code-proxy/pull/133)
and [#134](https://github.com/raine/claude-code-proxy/pull/134), at commit
`a912eb85d6a16ed576681d4ad67606c30b2e8bf3` on `srnnkls/claude-code-proxy`'s
`local/anthropic-dashboard` branch.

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

Rebuild this exact version:

```sh
cargo install --git https://github.com/srnnkls/claude-code-proxy \
  --rev a912eb85d6a16ed576681d4ad67606c30b2e8bf3 --locked --root "$HOME/.local"
mise run claude-proxy:restart
```
