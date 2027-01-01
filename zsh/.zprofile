
eval "$(/opt/homebrew/bin/brew shellenv)"

# >>> Codex installer >>>
export PATH="/Users/mgenov/.local/bin:$PATH"
# <<< Codex installer <<<

# Emacs.app runs a non-interactive login shell when launched from the Dock.
# Interactive shells already set these paths and load zsh-nvm in .zshrc.
if [[ ! -o interactive ]]; then
  typeset -U path
  path=("$HOME/.bun/bin" /opt/homebrew/opt/mongodb-community@5.0/bin
        "$HOME/.yarn/bin" "$HOME/.local/bin" "$HOME/bin"
        /usr/local/sbin /usr/local/bin "${path[@]}" "$HOME/development/go/bin"
        "$HOME/development/android-sdk-macosx"/{tools,platform-tools})

  # Resolve a pinned nvm default without loading nvm on each launch.
  nvm_dir=${NVM_DIR:-$HOME/.nvm}
  if [[ -r $nvm_dir/alias/default ]]; then
    node_bin="$nvm_dir/versions/node/$(<"$nvm_dir/alias/default")/bin"
    if [[ -x $node_bin/node ]]; then
      path=("$node_bin" "${path[@]}")
    elif [[ -s $nvm_dir/nvm.sh ]]; then
      # Symbolic defaults such as lts/* need nvm's alias resolution.
      source "$nvm_dir/nvm.sh" --no-use
      nvm use --silent default >/dev/null
    fi
    unset node_bin
  fi
  unset nvm_dir
fi
