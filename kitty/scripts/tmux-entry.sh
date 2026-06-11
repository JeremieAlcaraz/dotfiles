#!/usr/bin/env zsh
# Kitty entrypoint managed by dotfiles.
#
# Open the default tmux session automatically, but when tmux exits/detaches,
# keep the Kitty window alive by falling back to a login shell. This makes it
# possible to detach and run debug attaches from outside tmux, e.g.:
#   TERM=xterm-256color tmux attach -t work

set -u

session="${KITTY_TMUX_SESSION:-main}"
# Prefer the local tmux 3.6b ASAN build while copy-mode crashes are under
# investigation. Override with TMUX_BIN=/opt/homebrew/bin/tmux if needed.
tmux_safe_bin="${TMUX_SAFE_BIN:-~/code/_lab/tmux-3.6b-asan/build-asan/tmux}"
if [[ -x "$tmux_safe_bin" ]]; then
  tmux_bin="${TMUX_BIN:-$tmux_safe_bin}"
  export ASAN_OPTIONS="${ASAN_OPTIONS:-abort_on_error=1:detect_leaks=0:halt_on_error=1:log_path=$HOME/.local/state/tmux-asan/main}"
  export MallocNanoZone=0
else
  tmux_bin="${TMUX_BIN:-/opt/homebrew/bin/tmux}"
fi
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
