# Local proxy

The installed build is a release of the `srnnkls/claude-code-proxy` fork: an
upstream release with the fork's `local` branch on top, which adds opt-in
Anthropic passthrough, direct DeepSeek access, and config-defined DeepSeek
model aliases. mise installs the release pinned as
`github:srnnkls/claude-code-proxy` in `mise/config.toml`.

The launchd agent `dev.mise.claude-code-proxy`, declared in
`[bootstrap.macos.launchd.agents]` of `mise/config.toml`, runs the proxy at
login and restarts it when it fails. A stop sends SIGTERM; launchd kills the
proxy 20 s later, cutting longer streams.

```sh
mise run claude-proxy:start    # start now and enable at login
mise run claude-proxy:stop     # graceful stop and disable at login
mise run claude-proxy:restart
mise run claude-proxy:status
mise run claude-proxy:monitor  # q or Ctrl-C detaches
```

Logs live in `~/.local/state/claude-code-proxy/service.log` and `proxy.log`.

Claude Code's user settings point to `http://127.0.0.1:18765`; run `claude`
normally while the service is running. Native Claude aliases route to Anthropic;
other models route to the provider that serves them, and the startup log lists
each provider's models.

## DeepSeek credentials

launchd starts the proxy through `fnox --non-interactive`. The tracked
`fnox.toml` points at `op://Employee/DeepSeek/api_key`; the machine-local
`fnox.local.toml` holds its age-encrypted snapshot. Startup reads only the
local snapshot and fails instead of prompting when it is unavailable.

The agent reads the age identity from the `fnox-age-key` Keychain item into
`FNOX_AGE_KEY` when it starts. On a new machine, or after changing the
1Password item, recreate the snapshot while signed in to the 1Password CLI:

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
release. Then raise the pin in `mise/config.toml`:

```sh
mise install
mise run claude-proxy:restart
```
