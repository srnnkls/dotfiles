# Set before /etc/zshrc so macOS Terminal's session restore never merges plain, timestamp-less history into ~/.zsh_history.
export SHELL_SESSIONS_DISABLE=1

# `mosh host` runs `ssh host mosh-server`, a non-interactive shell that sources only .zshenv;
# Homebrew's PATH is set in .zprofile (login-only), so mosh-server needs resolving here too.
export PATH="/opt/homebrew/bin:$PATH"

# Shells that never run `mise activate` would otherwise resolve rustup's cargo and bypass the mbx build cache.
export PATH="$HOME/Library/Application Support/mbx/bin:$PATH"

# `tssh --udp host` likewise runs `ssh host tsshd`, which mise installs; appended so `mise activate` keeps precedence.
export PATH="$PATH:$HOME/.local/share/mise/shims"

# mosh-server aborts without a UTF-8 locale; the non-interactive SSH env supplies none, so default one.
: ${LANG:=en_US.UTF-8}
export LANG

# A mosh-server whose client has been gone for a day exits, along with the herdr client it hosts.
export MOSH_SERVER_NETWORK_TMOUT=86400

export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_BUNDLE_FILE="$HOME/.config/homebrew/Brewfile"
