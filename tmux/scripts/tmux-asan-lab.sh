#!/usr/bin/env bash
# Start or attach a separate tmux ASAN lab server. Does not touch the normal tmux server.
set -euo pipefail
TMUX_ASAN_BIN="${TMUX_ASAN_BIN:-~/code/_lab/tmux-3.6b-asan/build-asan/tmux}"
LAB_SOCKET="${TMUX_ASAN_SOCKET:-tmux-asan-lab}"
CONF="${TMUX_ASAN_CONF:-~/dotfiles/tmux/tmux.asan.conf}"
LOG_DIR="${TMUX_ASAN_LOG_DIR:-$HOME/.local/state/tmux-asan}"
mkdir -p "$LOG_DIR"
if [ ! -x "$TMUX_ASAN_BIN" ]; then
  echo "missing ASAN tmux binary: $TMUX_ASAN_BIN" >&2
  echo "build it from ~/code/_lab/tmux-asan/build-asan" >&2
  exit 1
fi
export ASAN_OPTIONS="${ASAN_OPTIONS:-abort_on_error=1:detect_leaks=0:halt_on_error=1:log_path=$LOG_DIR/asan}"
export MallocNanoZone=0
if "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" has-session 2>/dev/null; then
  exec "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" attach-session
fi
exec "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" -f "$CONF" new-session -s asan -c "$PWD"
