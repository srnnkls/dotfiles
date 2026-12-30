# Local proxy

The installed build is a release of the `srnnkls/claude-code-proxy` fork: an
upstream release with the fork's `local` branch on top, which adds opt-in
Anthropic passthrough, a direct DeepSeek-compatible provider, and
config-defined model aliases. mise installs the release pinned as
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

`zsh/.zshenv` defaults `ANTHROPIC_BASE_URL` to `http://127.0.0.1:18765`; run
`claude` normally while the service is running, or `ANTHROPIC_BASE_URL= claude`
to reach Anthropic without the proxy. Native Claude aliases route to Anthropic;
other models route to the provider that serves them, and the startup log lists
each provider's models.

## DeepSeek provider

The proxy's `deepseek` provider points at Entrim (`https://api.entrim.ai`),
which serves the Anthropic Messages API. `config.json` lists the Entrim models
and the aliases Claude Code uses, such as `deepseek-flash` and `glm-5.3`.
Returning to native DeepSeek means dropping `deepseek.baseUrl`, the Entrim
models and aliases, and `CCP_DEEPSEEK_API_KEY`.

## Credentials

launchd starts the proxy through `fnox --non-interactive`. The tracked
`fnox.toml` maps `CCP_DEEPSEEK_API_KEY` to the Entrim key and keeps the native
`DEEPSEEK_API_KEY` beside it; the proxy prefers `CCP_DEEPSEEK_API_KEY`. The
machine-local `fnox.local.toml` holds age-encrypted snapshots of both. Startup
reads only the local snapshots and fails instead of prompting when one is
missing.

The agent reads the age identity from the login Keychain item `fnox-age-key`
into `FNOX_AGE_KEY` when it starts. Each machine has its own. On a new machine,
generate one and name its public key in `fnox.local.toml`, which overrides the
recipient in `fnox/config.toml`:

```sh
cd ~/.config/claude-code-proxy
key=$(age-keygen 2>/dev/null | grep '^AGE-SECRET-KEY-')
printf 'add-generic-password -s fnox-age-key -a "%s" -w "%s"\n' "$USER" "$key" | security -i
printf '[providers]\nage-local = { type = "age", recipients = ["%s"] }\n' \
  "$(printf '%s\n' "$key" | age-keygen -y)" >fnox.local.toml
unset key
```

Then, and after adding a secret or changing a 1Password item, write the
snapshots while signed in to the 1Password CLI. Run `fnox` from the config
directory: with an explicit `-c` path it skips `fnox.local.toml`.

```sh
cd ~/.config/claude-code-proxy
fnox sync --provider age-local --local-file --force \
  CCP_DEEPSEEK_API_KEY DEEPSEEK_API_KEY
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
