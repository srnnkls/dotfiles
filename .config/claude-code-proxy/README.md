# Local proxy

The installed build is the `v0.1.49-local.1` release of the
`srnnkls/claude-code-proxy` fork: upstream `v0.1.49` with the fork's `local`
branch on top, which adds opt-in Anthropic passthrough, direct DeepSeek access,
and config-defined DeepSeek model aliases. mise installs it from the
`github:srnnkls/claude-code-proxy` pin in `.config/mise/config.toml`.

```sh
mise run claude-proxy:start    # start now and enable at login
mise run claude-proxy:stop     # graceful stop and disable at login
mise run claude-proxy:restart
mise run claude-proxy:status
mise run claude-proxy:monitor  # q or Ctrl-C detaches
```

launchd owns the proxy and starts it through `mise exec`; the dashboard only
reads its state. Logs live in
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

Decrypting the snapshot needs the age identity in the `fnox-age-key` Keychain
item, which `.config/mise/config.local.toml` exports as `FNOX_AGE_KEY`. On a new
machine, or after changing the 1Password item, recreate the snapshot while
signed in to the 1Password CLI:

```sh
fnox -c ~/.config/claude-code-proxy/fnox.toml sync \
  --provider age-local --local-file --force DEEPSEEK_API_KEY
mise run claude-proxy:restart
```

## Update

In `~/projects/claude-code-proxy`, rebase `local` onto the upstream tag, set the
`Cargo.toml` version to `<upstream>-local.<n>`, and push the matching `v` tag to
`origin`; the release workflow publishes the binaries. When the macOS runner
never picks up the darwin-arm64 job, build it locally and upload it to the
release. Then raise the pin in `.config/mise/config.toml`:

```sh
mise install
mise run claude-proxy:restart
```
