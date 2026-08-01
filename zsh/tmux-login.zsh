# On an interactive SSH login, offer existing tmux sessions before the prompt.
# Escape (or Skip) continues to a normal shell.
if [[ -n "${SSH_TTY:-}" &&
      -z "${TMUX:-}" &&
      "${TERM:-}" != "dumb" &&
      "${TERM_PROGRAM:-}" != "vscode" &&
      -t 0 &&
      -t 1 &&
      -x "$HOME/.local/bin/tmux-session-picker" ]]; then
  "$HOME/.local/bin/tmux-session-picker"
fi
