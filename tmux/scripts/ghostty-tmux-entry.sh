#!/usr/bin/env bash
# Ghostty entrypoint for tmux.
# Starts/attaches the default tmux server and forces a robust restore on fresh
# server start. This avoids tmux-continuum's conservative auto-restore skip when
# other tmux servers (-L/-S) are running in the background.

set -u

# Use the local tmux 3.5a build. Homebrew 3.6b crashes in copy-mode on macOS
# 26.1 (grid_free_line/window_copy_clone_screen) when scrolling history.
TMUX_BIN="${TMUX_STABLE_BIN:-$HOME/.local/opt/tmux-3.5a/bin/tmux}"

# Ghostty/Kitty terminfo appears to trigger the tmux 3.6b copy-mode invalid-free
# much more often than WezTerm. Keep the real terminal app, but present a
# conservative client terminfo to tmux. Override with TMUX_CLIENT_TERM=xterm-ghostty
# to compare against native Ghostty again.
export TERM="${TMUX_CLIENT_TERM:-xterm-256color}"
BOOTSTRAP_SESSION="__ghostty_restore_bootstrap"
DEFAULT_SESSION="main"
PREFERRED_SESSION="work"
RESTORE_SCRIPT="$HOME/.config/tmux/plugins/tmux-assistant-resurrect/scripts/restore-last-good.sh"
ASSISTANT_RESTORE_SCRIPT="$HOME/.config/tmux/plugins/tmux-assistant-resurrect/scripts/restore-assistant-sessions.sh"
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

reconcile_assistants() {
  if [ ! -x "$ASSISTANT_RESTORE_SCRIPT" ]; then
    log "assistant reconciliation skipped: missing executable $ASSISTANT_RESTORE_SCRIPT"
    return 0
  fi

  # macOS logout can kill pane children while leaving the tmux server and its
  # work session alive. Reconcile in the background so attach_best can attach a
  # real terminal first; the restore script skips panes that still run an
  # assistant and only resumes missing ones from the saved sidecar.
  (
    "$ASSISTANT_RESTORE_SCRIPT" >> "$LOG_FILE" 2>&1 || log "assistant reconciliation exited non-zero"
    log "assistant reconciliation finished"
  ) &
  log "assistant reconciliation queued"
}

restore_if_needed() {
  # Restore the complete layout only if the normal work session is absent.
  # When it still exists, its assistant processes may nevertheless have been
  # killed by macOS logout, so run the lighter per-pane reconciliation.
  if "$TMUX_BIN" has-session -t "$PREFERRED_SESSION" 2>/dev/null; then
    log "layout restore skipped: session '$PREFERRED_SESSION' already exists"
    reconcile_assistants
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
