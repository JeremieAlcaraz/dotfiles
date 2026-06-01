#!/usr/bin/env bash
# Hook-safe wrapper around tmux-snapshot-json.sh.
# Keeps tmux hooks non-blocking, debounced, and failure-tolerant.
set -u

STATE_DIR="${TMUX_STATE_DIR:-$HOME/.local/state/tmux}"
LOG_FILE="$STATE_DIR/snapshot-hook.log"
LOCK_DIR="${TMPDIR:-/tmp}/tmux-snapshot-hook.$(id -u).lock"
SNAPSHOT_SCRIPT="${TMUX_SNAPSHOT_SCRIPT:-$HOME/.config/tmux/scripts/tmux-snapshot-json.sh}"
EVENT="${1:-hook}"
SESSION="${2:-}"
WINDOW="${3:-}"
PANE="${4:-}"

mkdir -p "$STATE_DIR"
log() {
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S%z')" "$*" >> "$LOG_FILE"
}

# Debounce hook storms. If a snapshot is already in progress, do not queue an
# unbounded backlog; the next structural hook will refresh state again.
if ! mkdir "$LOCK_DIR" 2>/dev/null; then
  # Clear stale locks after 10 seconds.
  if [ -d "$LOCK_DIR" ] && [ $(( $(date +%s) - $(stat -f %m "$LOCK_DIR" 2>/dev/null || echo 0) )) -gt 10 ]; then
    rmdir "$LOCK_DIR" 2>/dev/null || true
  else
    log "skip event=$EVENT session=$SESSION window=$WINDOW pane=$PANE reason=locked"
    exit 0
  fi
  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    log "skip event=$EVENT session=$SESSION window=$WINDOW pane=$PANE reason=locked-after-stale-clear"
    exit 0
  fi
fi
trap 'rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT INT TERM

if [ ! -x "$SNAPSHOT_SCRIPT" ]; then
  log "fail event=$EVENT session=$SESSION window=$WINDOW pane=$PANE reason=missing-script path=$SNAPSHOT_SCRIPT"
  exit 0
fi

# Let rapid tmux operations settle, but keep this small so hooks remain cheap.
sleep "${TMUX_SNAPSHOT_HOOK_DELAY:-0.2}"

if TMUX_SNAPSHOT_REASON="$EVENT" "$SNAPSHOT_SCRIPT" --quiet >> "$LOG_FILE" 2>&1; then
  log "ok event=$EVENT session=$SESSION window=$WINDOW pane=$PANE"
else
  status=$?
  log "fail event=$EVENT session=$SESSION window=$WINDOW pane=$PANE status=$status"
fi

exit 0
