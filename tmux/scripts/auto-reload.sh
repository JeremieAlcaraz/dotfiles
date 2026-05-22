#!/usr/bin/env bash
set -euo pipefail

# Auto-source tmux config when it changes.
# Guarded by a pid file so re-sourcing tmux.conf does not spawn duplicate watchers.

TMUX_BIN="${TMUX_BIN:-tmux}"
INTERVAL="${TMUX_AUTO_RELOAD_INTERVAL:-1}"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/tmux"
PID_FILE="$STATE_DIR/auto-reload.pid"
LOG_FILE="$STATE_DIR/auto-reload.log"
CONFIG_DIR="${TMUX_CONFIG_DIR:-$HOME/.config/tmux}"
FILES=(
  "$CONFIG_DIR/tmux.conf"
  "$CONFIG_DIR/tmux.reset.conf"
)

mkdir -p "$STATE_DIR"

log() {
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S%z')" "$*" >> "$LOG_FILE"
}

mtime() {
  if stat -f %m "$1" >/dev/null 2>&1; then
    stat -f %m "$1"
  else
    stat -c %Y "$1"
  fi
}

fingerprint() {
  local file
  for file in "${FILES[@]}"; do
    if [ -f "$file" ]; then
      printf '%s:%s\n' "$file" "$(mtime "$file")"
    fi
  done
}

already_running() {
  if [ -f "$PID_FILE" ]; then
    local pid
    pid="$(cat "$PID_FILE" 2>/dev/null || true)"
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      return 0
    fi
  fi
  return 1
}

case "${1:-start}" in
  start)
    if already_running; then
      exit 0
    fi
    echo $$ > "$PID_FILE"
    trap 'rm -f "$PID_FILE"' EXIT INT TERM
    log "started pid=$$ files=${FILES[*]}"

    last="$(fingerprint)"
    while "$TMUX_BIN" list-sessions >/dev/null 2>&1; do
      sleep "$INTERVAL"
      current="$(fingerprint)"
      if [ "$current" != "$last" ]; then
        last="$current"
        if "$TMUX_BIN" source-file "$CONFIG_DIR/tmux.conf" >/dev/null 2>&1; then
          "$TMUX_BIN" display-message "tmux config reloaded"
          log "reloaded"
        else
          "$TMUX_BIN" display-message "tmux config reload failed; see $LOG_FILE"
          log "reload failed"
        fi
      fi
    done
    log "stopped: no tmux server"
    ;;
  stop)
    if [ -f "$PID_FILE" ]; then
      kill "$(cat "$PID_FILE")" 2>/dev/null || true
      rm -f "$PID_FILE"
      log "stopped by request"
    fi
    ;;
  status)
    if already_running; then
      echo "running pid=$(cat "$PID_FILE")"
    else
      echo "stopped"
    fi
    ;;
  *)
    echo "usage: $0 {start|stop|status}" >&2
    exit 2
    ;;
esac
