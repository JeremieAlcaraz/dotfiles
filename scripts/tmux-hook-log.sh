#!/usr/bin/env bash
set -u
LOG_DIR="${TMUX_AUDIT_DIR:-$HOME/.local/state/tmux-audit}"
mkdir -p "$LOG_DIR"
{
  printf '[%s] hook event=%q session=%q window=%q pane=%q client=%q pid=%q cwd=%q\n' \
    "$(date '+%Y-%m-%d %H:%M:%S%z')" \
    "${1:-}" "${2:-}" "${3:-}" "${4:-}" "${5:-}" "${6:-}" "${7:-}"
} >> "$LOG_DIR/hooks.log" 2>&1
