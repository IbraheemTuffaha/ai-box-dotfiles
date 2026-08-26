#!/usr/bin/env bash

set -euo pipefail

repo_dir=$(
  CDPATH= cd -- "$(dirname -- "$0")" &&
    pwd
)
backup_timestamp=$(date -u +%Y%m%dT%H%M%SZ)

link_file() {
  local source_path=$1
  local target_path=$2
  local backup_path

  mkdir -p "$(dirname -- "$target_path")"

  if [[ -L "$target_path" &&
        "$(readlink -f -- "$target_path")" == "$(readlink -f -- "$source_path")" ]]; then
    return
  fi

  if [[ -e "$target_path" || -L "$target_path" ]]; then
    backup_path="${target_path}.pre-dotfiles-${backup_timestamp}"
    mv -- "$target_path" "$backup_path"
    printf 'Backed up %s to %s\n' "$target_path" "$backup_path"
  fi

  ln -s -- "$source_path" "$target_path"
  printf 'Linked %s -> %s\n' "$target_path" "$source_path"
}

link_file "$repo_dir/tmux/tmux.conf" "$HOME/.tmux.conf"
link_file "$repo_dir/bin/tmux-fixed-setup" "$HOME/.local/bin/tmux-fixed-setup"
link_file "$repo_dir/bin/tmux-session-picker" "$HOME/.local/bin/tmux-session-picker"
link_file "$repo_dir/bin/tmux-shortcuts" "$HOME/.local/bin/tmux-shortcuts"
link_file "$repo_dir/zsh/tmux-login.zsh" "$HOME/.config/zsh/tmux-login.zsh"
link_file "$repo_dir/zsh/zshenv" "$HOME/.zshenv"
link_file "$repo_dir/zsh/zshrc" "$HOME/.zshrc"
link_file "$repo_dir/mise/config.toml" "$HOME/.config/mise/config.toml"

if tmux list-sessions >/dev/null 2>&1; then
  tmux source-file "$HOME/.tmux.conf"
fi

printf '\nDotfiles installed from %s\n' "$repo_dir"
