#!/usr/bin/env bash
# Fast async logger for copy-mode entry. No tmux calls; all context is passed by
# tmux format expansion. Must always exit 0 to avoid tmux run-shell noise.
set -u
LOG_DIR="${TMUX_AUDIT_DIR:-$HOME/.local/state/tmux-audit}"
LOG="$LOG_DIR/copy-mode-enter.log"
mkdir -p "$LOG_DIR" 2>/dev/null || exit 0
trigger="${1:-unknown}"
target="${2:-}"
pane="${3:-}"
history="${4:-}"
cmd="${5:-}"
pid="${6:-}"
title="${7:-}"
cwd="${8:-}"
client="${9:-}"
server_pid="${10:-}"
printf '[%s] trigger=%s target=%s pane=%s history=%s cmd=%s pid=%s title=%s cwd=%s client=%s server_pid=%s\n' \
  "$(date '+%Y-%m-%d %H:%M:%S%z')" "$trigger" "$target" "$pane" "$history" "$cmd" "$pid" "$title" "$cwd" "$client" "$server_pid" >> "$LOG" 2>/dev/null || true
exit 0
