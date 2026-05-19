#!/usr/bin/env bash
set -euo pipefail

log_file="${TMUX_KILL_LOG_FILE:-$HOME/.local/state/tmux/kill.log}"
mkdir -p "$(dirname "$log_file")"

# Args are passed from tmux format strings.
session_name="${1:-}"
window_index="${2:-}"
window_name="${3:-}"
pane_index="${4:-}"
pane_id="${5:-}"
pane_tty="${6:-}"
pane_current_command="${7:-}"
pane_current_path="${8:-}"

printf '%s action=kill-pane session=%q window=%q(%q) pane=%q id=%q tty=%q cmd=%q path=%q\n' \
  "$(date '+%Y-%m-%dT%H:%M:%S%z')" \
  "$session_name" "$window_index" "$window_name" "$pane_index" "$pane_id" "$pane_tty" "$pane_current_command" "$pane_current_path" \
  >> "$log_file"
