#!/usr/bin/env bash
# Kitty entrypoint managed by dotfiles.
#
# Start/attach tmux and force a robust restore when the preferred work session
# is missing. This mirrors the Ghostty entrypoint; plain `tmux new-session -A -s
# main` creates an empty server and can let continuum overwrite the rich snapshot
# before `work` is restored.

set -u

# Use the dotfiles tmux wrapper by default so Kitty follows the same pinned tmux
# runtime as other terminals (currently 3.6a via scripts/tmux-audit-wrap.sh).
TMUX_BIN="${TMUX_BIN:-$HOME/.local/bin/tmux}"
if [[ ! -x "$TMUX_BIN" ]]; then
  TMUX_BIN="$HOME/.local/opt/tmux-3.6a/bin/tmux"
fi
if [[ ! -x "$TMUX_BIN" ]]; then
  TMUX_BIN="$(command -v tmux 2>/dev/null || true)"
fi

# Plugin hooks invoke `tmux` by name. Kitty starts with a minimal GUI PATH, so
# expose the selected/pinned binary to every restore and save hook.
if [[ -n "$TMUX_BIN" ]]; then
  PATH="$(dirname "$TMUX_BIN"):$PATH"
  export PATH
fi

# Native xterm-kitty terminfo appears to trigger the tmux 3.6b copy-mode
# invalid-free much more often. Present a conservative client terminfo to tmux;
# override with TMUX_CLIENT_TERM=xterm-kitty to compare against native Kitty.
export TERM="${TMUX_CLIENT_TERM:-xterm-256color}"

BOOTSTRAP_SESSION="__kitty_restore_bootstrap"
DEFAULT_SESSION="${KITTY_TMUX_SESSION:-main}"
PREFERRED_SESSION="${KITTY_TMUX_PREFERRED_SESSION:-work}"
ASSIST_PLUGIN="$HOME/.config/tmux/plugins/tmux-assistant-resurrect"
RESTORE_SCRIPT="${TMUX_RESTORE_SCRIPT:-$ASSIST_PLUGIN/scripts/restore-last-good.sh}"
ASSISTANT_RESTORE_SCRIPT="${TMUX_ASSISTANT_RESTORE_SCRIPT:-$ASSIST_PLUGIN/scripts/restore-assistant-sessions.sh}"
LOG_DIR="$HOME/.tmux/resurrect"
LOG_FILE="$LOG_DIR/kitty-entry.log"
LOGIN_SHELL="${SHELL:-/etc/profiles/per-user/jeremiealcaraz/bin/zsh}"
RESTORE_TIMEOUT_SECONDS="${KITTY_TMUX_RESTORE_TIMEOUT_SECONDS:-180}"

mkdir -p "$LOG_DIR"

log() {
  printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >> "$LOG_FILE"
}

if [[ -z "$TMUX_BIN" ]]; then
  printf 'kitty tmux entry: tmux not found; opening login shell instead\n' >&2
  exec "$LOGIN_SHELL" -l
fi

# If this script is ever invoked from inside tmux, do not nest another client.
if [[ -n "${TMUX:-}" ]]; then
  exec "$LOGIN_SHELL" -l
fi

session_count() {
  "$TMUX_BIN" list-sessions 2>/dev/null | wc -l | tr -d ' '
}

load_assistant_resurrect() {
  if [[ -x "$ASSIST_PLUGIN/tmux-assistant-resurrect.tmux" ]]; then
    bash "$ASSIST_PLUGIN/tmux-assistant-resurrect.tmux" >> "$LOG_FILE" 2>&1 || \
      log "assistant-resurrect plugin setup failed"
  fi
}

first_session() {
  "$TMUX_BIN" list-sessions -F '#{session_name}' 2>/dev/null | head -1
}

attach_best() {
  if "$TMUX_BIN" has-session -t "$PREFERRED_SESSION" 2>/dev/null; then
    exec "$TMUX_BIN" attach-session -t "$PREFERRED_SESSION"
  fi
  exec "$TMUX_BIN" new-session -A -s "$DEFAULT_SESSION"
}

reconcile_assistants() {
  if [[ ! -x "$ASSISTANT_RESTORE_SCRIPT" ]]; then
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
  if "$TMUX_BIN" has-session -t "$PREFERRED_SESSION" 2>/dev/null; then
    log "layout restore skipped: session '$PREFERRED_SESSION' already exists"
    reconcile_assistants
    return 0
  fi

  if [[ ! -x "$RESTORE_SCRIPT" ]]; then
    log "restore skipped: missing executable $RESTORE_SCRIPT"
    return 0
  fi

  local target_session wait_channel pane_id
  target_session="$(first_session)"
  if [[ -z "$target_session" ]]; then
    target_session="$BOOTSTRAP_SESSION"
    "$TMUX_BIN" new-session -d -s "$target_session" -c "$HOME"
  fi

  wait_channel="kitty-restore-${RANDOM}-$$"
  log "restore starting in tmux session '$target_session' via $RESTORE_SCRIPT"

  pane_id="$(
    "$TMUX_BIN" new-window -d -P -F '#{pane_id}' -t "$target_session" -n restore-work \
      "'$RESTORE_SCRIPT' >> '$LOG_FILE' 2>&1; status=\$?; printf '[%s] restore pane exited status=%s\\n' \"\$(date -u +%Y-%m-%dT%H:%M:%SZ)\" \"\$status\" >> '$LOG_FILE'; '$TMUX_BIN' wait-for -S '$wait_channel'; sleep 1"
  )" || {
    log "restore failed: could not create restore window in '$target_session'"
    return 0
  }

  # The restore window can disappear before its trailing wait-for signal runs
  # (for example when resurrect rebuilds the bootstrap session). Never leave
  # Kitty permanently blank: a watchdog releases the waiter after a bounded
  # recovery period and attach_best() then provides a usable shell/session.
  (
    sleep "$RESTORE_TIMEOUT_SECONDS"
    log "restore timeout after ${RESTORE_TIMEOUT_SECONDS}s; releasing Kitty startup"
    "$TMUX_BIN" wait-for -S "$wait_channel" 2>/dev/null || true
  ) &
  local watchdog_pid=$!

  "$TMUX_BIN" wait-for "$wait_channel" || true
  kill "$watchdog_pid" 2>/dev/null || true
  wait "$watchdog_pid" 2>/dev/null || true
  "$TMUX_BIN" kill-pane -t "$pane_id" 2>/dev/null || true
  log "restore finished; sessions=$(session_count)"
}

if ! "$TMUX_BIN" has-session 2>/dev/null; then
  log "no default tmux server; creating temporary bootstrap session '$BOOTSTRAP_SESSION'"
  "$TMUX_BIN" new-session -d -s "$BOOTSTRAP_SESSION" -c "$HOME"
  "$TMUX_BIN" source-file "$HOME/.tmux.conf" >> "$LOG_FILE" 2>&1 || true
  load_assistant_resurrect
  restore_if_needed
  if "$TMUX_BIN" has-session -t "$PREFERRED_SESSION" 2>/dev/null; then
    "$TMUX_BIN" kill-session -t "$BOOTSTRAP_SESSION" 2>/dev/null || true
  fi
  attach_best
fi

log "default tmux server exists; sessions=$(session_count)"
"$TMUX_BIN" source-file "$HOME/.tmux.conf" >> "$LOG_FILE" 2>&1 || true
load_assistant_resurrect
restore_if_needed
attach_best
