eval "$(/opt/homebrew/bin/brew shellenv)"
export PATH="$HOME/.local/wrappers:$HOME/.local/bin:$PATH"

# Added by Kiri: its docker and kiri commands (kiri setup --uninstall removes this)
case ":$PATH:" in *":$HOME/.kiri/bin:"*) ;; *) export PATH="$PATH:$HOME/.kiri/bin" ;; esac
