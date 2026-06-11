#!/usr/bin/env bash
# Ghostty entrypoint for tmux.
# Starts/attaches the default tmux server and forces a robust restore on fresh
# server start. This avoids tmux-continuum's conservative auto-restore skip when
# other tmux servers (-L/-S) are running in the background.

set -u

# Prefer the local tmux 3.6b ASAN build for runtime sessions while macOS
# copy-mode crashes are under investigation. It keeps the same tmux version as
# Homebrew but uses ASAN's allocator/guards, which has been much more stable in
# realistic testing. Override with TMUX_STABLE_BIN=/opt/homebrew/opt/tmux/bin/tmux.
TMUX_SAFE_BIN="${TMUX_SAFE_BIN:-~/code/_lab/tmux-3.6b-asan/build-asan/tmux}"
if [ -x "$TMUX_SAFE_BIN" ]; then
  TMUX_BIN="${TMUX_STABLE_BIN:-$TMUX_SAFE_BIN}"
  export ASAN_OPTIONS="${ASAN_OPTIONS:-abort_on_error=1:detect_leaks=0:halt_on_error=1:log_path=$HOME/.local/state/tmux-asan/main}"
  export MallocNanoZone=0
else
  TMUX_BIN="${TMUX_STABLE_BIN:-/opt/homebrew/opt/tmux/bin/tmux}"
fi
BOOTSTRAP_SESSION="__ghostty_restore_bootstrap"
DEFAULT_SESSION="main"
PREFERRED_SESSION="work"
RESTORE_SCRIPT="$HOME/.config/tmux/plugins/tmux-assistant-resurrect/scripts/restore-last-good.sh"
LOG_DIR="$HOME/.tmux/resurrect"
LOG_FILE="$LOG_DIR/ghostty-entry.log"

mkdir -p "$LOG_DIR"

log() {
  printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >> "$LOG_FILE"
}

session_count() {
  "$TMUX_BIN" list-sessions 2>/dev/null | wc -l | tr -d ' '
}

attach_best() {
  if "$TMUX_BIN" has-session -t "$PREFERRED_SESSION" 2>/dev/null; then
    exec "$TMUX_BIN" attach-session -t "$PREFERRED_SESSION"
  fi
  exec "$TMUX_BIN" new-session -A -s "$DEFAULT_SESSION"
}

restore_if_needed() {
  # Restore only if the normal work session is absent. This keeps opening a new
  # Ghostty window cheap once the environment is already restored, while still
  # fixing partial/bootstrap states.
  if "$TMUX_BIN" has-session -t "$PREFERRED_SESSION" 2>/dev/null; then
    log "restore skipped: session '$PREFERRED_SESSION' already exists"
    return 0
  fi

  if [ ! -x "$RESTORE_SCRIPT" ]; then
    log "restore skipped: missing executable $RESTORE_SCRIPT"
    return 0
  fi

  log "restore starting via $RESTORE_SCRIPT"
  "$RESTORE_SCRIPT" >> "$LOG_FILE" 2>&1 || log "restore exited non-zero"
  log "restore finished; sessions=$(session_count)"
}

if ! "$TMUX_BIN" has-session 2>/dev/null; then
  log "no default tmux server; creating temporary bootstrap session '$BOOTSTRAP_SESSION'"
  "$TMUX_BIN" new-session -d -s "$BOOTSTRAP_SESSION" -c "$HOME"
  "$TMUX_BIN" source-file "$HOME/.tmux.conf" >> "$LOG_FILE" 2>&1 || true
  restore_if_needed
  if "$TMUX_BIN" has-session -t "$PREFERRED_SESSION" 2>/dev/null; then
    "$TMUX_BIN" kill-session -t "$BOOTSTRAP_SESSION" 2>/dev/null || true
  fi
  attach_best
fi

log "default tmux server exists; sessions=$(session_count)"
"$TMUX_BIN" source-file "$HOME/.tmux.conf" >> "$LOG_FILE" 2>&1 || true
restore_if_needed
attach_best
