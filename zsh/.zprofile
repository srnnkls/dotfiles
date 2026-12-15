eval "$(/opt/homebrew/bin/brew shellenv)"
path=(~/.local/wrappers ~/.local/bin /usr/local/google-cloud-sdk/bin(N/) $path ~/go/bin ~/.config/emacs/bin)

# Added by Kiri: its docker and kiri commands (kiri setup --uninstall removes this)
case ":$PATH:" in *":$HOME/.kiri/bin:"*) ;; *) export PATH="$PATH:$HOME/.kiri/bin" ;; esac
