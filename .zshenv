# Set before /etc/zshrc so macOS Terminal's session restore never merges plain, timestamp-less history into ~/.zsh_history.
export SHELL_SESSIONS_DISABLE=1

# `ssh host cmd` runs a non-interactive shell that sources only .zshenv;
# Homebrew's PATH is set in .zprofile (login-only), so brew binaries need resolving here too.
export PATH="/opt/homebrew/bin:$PATH"

# Shells that never run `mise activate` would otherwise resolve rustup's cargo and bypass the mbx build cache.
export PATH="$HOME/Library/Application Support/mbx/bin:$PATH"

# `tssh --udp host` runs `ssh host tsshd`, which mise installs; appended so `mise activate` keeps precedence.
export PATH="$PATH:$HOME/.local/share/mise/shims"

# The non-interactive SSH env supplies no locale, so default to UTF-8.
: ${LANG:=en_US.UTF-8}
export LANG

: ${XDG_CONFIG_HOME:=$HOME/.config} ${XDG_STATE_HOME:=$HOME/.local/state}
: ${XDG_DATA_HOME:=$HOME/.local/share} ${XDG_CACHE_HOME:=$HOME/.cache}
export XDG_CONFIG_HOME XDG_STATE_HOME XDG_DATA_HOME XDG_CACHE_HOME

# rg reads a config only from this variable; --follow traverses the symlinked dotfiles, for agent shells too.
export RIPGREP_CONFIG_PATH="$HOME/.config/ripgrep/config"

export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ENV_HINTS=1
