#!/usr/bin/env zsh
# Kitty entrypoint managed by dotfiles.
#
# Open the default tmux session automatically, but when tmux exits/detaches,
# keep the Kitty window alive by falling back to a login shell. This makes it
# possible to detach and run debug attaches from outside tmux, e.g.:
#   TERM=xterm-256color tmux attach -t work

set -u

session="${KITTY_TMUX_SESSION:-main}"
tmux_bin="${TMUX_BIN:-/opt/homebrew/bin/tmux}"
# Native xterm-kitty terminfo appears to trigger the tmux 3.6b copy-mode
# invalid-free much more often. Present a conservative client terminfo to tmux;
# override with TMUX_CLIENT_TERM=xterm-kitty to compare against native Kitty.
export TERM="${TMUX_CLIENT_TERM:-xterm-256color}"
login_shell="${SHELL:-/etc/profiles/per-user/jeremiealcaraz/bin/zsh}"

if [[ ! -x "$tmux_bin" ]]; then
  tmux_bin="$(command -v tmux 2>/dev/null || true)"
fi

# If this script is ever invoked from inside tmux, do not nest another client.
if [[ -n "${TMUX:-}" ]]; then
  exec "$login_shell" -l
fi

if [[ -n "$tmux_bin" ]]; then
  "$tmux_bin" new-session -A -s "$session"
else
  print -u2 "kitty tmux entry: tmux not found; opening login shell instead"
fi

exec "$login_shell" -l
