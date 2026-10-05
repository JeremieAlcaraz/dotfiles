#!/usr/bin/env bash
# Start/attach tmux without depending on session names. Only a server without
# real sessions needs a full resurrect restore; renames must never trigger one.
set -u

TMUX_BIN="${TMUX_BIN:-$HOME/.local/bin/tmux}"
if [[ ! -x "$TMUX_BIN" ]]; then
  TMUX_BIN="$HOME/.local/opt/tmux-3.6a/bin/tmux"
fi
if [[ ! -x "$TMUX_BIN" ]]; then
  TMUX_BIN="$(command -v tmux 2>/dev/null || true)"
fi
if [[ -n "$TMUX_BIN" ]]; then
  PATH="$(dirname "$TMUX_BIN"):$PATH"
  export PATH
fi
export TERM="${TMUX_CLIENT_TERM:-xterm-256color}"

BOOTSTRAP_SESSION="__kitty_restore_bootstrap"
DEFAULT_SESSION="${KITTY_TMUX_SESSION:-main}"
PREFERRED_SESSION="${KITTY_TMUX_PREFERRED_SESSION:-}"
ASSIST_PLUGIN="$HOME/.config/tmux/plugins/tmux-assistant-resurrect"
RESTORE_SCRIPT="${TMUX_RESTORE_SCRIPT:-$ASSIST_PLUGIN/scripts/restore-last-good.sh}"
ASSISTANT_RESTORE_SCRIPT="${TMUX_ASSISTANT_RESTORE_SCRIPT:-$ASSIST_PLUGIN/scripts/restore-assistant-sessions.sh}"
LOG_DIR="$HOME/.tmux/resurrect"
LOG_FILE="$LOG_DIR/kitty-entry.log"
LOGIN_SHELL="${SHELL:-/bin/zsh}"
ENTRY_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
RESTORE_TIMEOUT_SECONDS="${KITTY_TMUX_RESTORE_TIMEOUT_SECONDS:-180}"
case "$RESTORE_TIMEOUT_SECONDS" in
  ''|*[!0-9]*|0) RESTORE_TIMEOUT_SECONDS=180 ;;
esac
mkdir -p "$LOG_DIR"
log() { printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >> "$LOG_FILE"; }

# Explicit bash runner: never rely on the user's default-shell syntax. Its
# completion file survives even if the restoring window vanishes afterward.
if [[ "${1:-}" == --restore-runner ]]; then
  lock_dir="$2"
  printf '%s\n' "$$" > "$lock_dir/pid"
  # Invoked indirectly by the EXIT trap.
  # shellcheck disable=SC2329
  finish_restore() {
    local restore_exit_code=$?
    log "restore pane exited status=$restore_exit_code"
    printf '%s\n' "$restore_exit_code" > "$lock_dir/done"
  }
  trap finish_restore EXIT
  "$RESTORE_SCRIPT" >> "$LOG_FILE" 2>&1
  exit $?
fi

if [[ -z "$TMUX_BIN" || -n "${TMUX:-}" ]]; then
  exec "$LOGIN_SHELL" -l
fi

# Use IDs for attachment: unlike names, they cannot be renamed or prefix-match
# another session. Most recently attached first, then ID for deterministic ties.
real_sessions() {
  "$TMUX_BIN" list-sessions -F '#{?session_last_attached,#{session_last_attached},0} #{session_id} #{session_name}' 2>/dev/null |
    awk '$3 != "__kitty_restore_bootstrap" && $3 != "__ghostty_restore_bootstrap"' |
    sort -k1,1nr -k2,2
}
best_session() {
  local rows
  rows="$(real_sessions)"
  if [[ -n "$PREFERRED_SESSION" ]]; then
    local preferred
    preferred="$(printf '%s\n' "$rows" | awk -v name="$PREFERRED_SESSION" '
      { id=$2; sub(/^[^ ]* [^ ]* /, ""); if ($0 == name) { print id; exit } }')"
    if [[ -n "$preferred" ]]; then printf '%s\n' "$preferred"; return; fi
  fi
  printf '%s\n' "$rows" | awk 'NF { print $2; exit }'
}
attach_best() {
  local target attempt
  # Sessions may disappear between selection and attachment; retry selection.
  for attempt in 1 2; do
    target="$(best_session)"
    [[ -n "$target" ]] || break
    log "attaching existing session id=$target attempt=$attempt"
    if "$TMUX_BIN" attach-session -t "$target"; then return 0; fi
  done
  log "opening fallback session '$DEFAULT_SESSION'"
  if "$TMUX_BIN" new-session -A -s "$DEFAULT_SESSION"; then return 0; fi
  log 'tmux attach failed; opening login shell'
  exec "$LOGIN_SHELL" -l
}
load_assistant_resurrect() {
  if [[ -x "$ASSIST_PLUGIN/tmux-assistant-resurrect.tmux" ]]; then
    bash "$ASSIST_PLUGIN/tmux-assistant-resurrect.tmux" >> "$LOG_FILE" 2>&1 || log 'assistant-resurrect plugin setup failed'
  fi
}
reconcile_assistants() {
  [[ -x "$ASSISTANT_RESTORE_SCRIPT" ]] || return 0
  (
    "$ASSISTANT_RESTORE_SCRIPT" >> "$LOG_FILE" 2>&1 || log 'assistant reconciliation exited non-zero'
    log 'assistant reconciliation finished'
  ) &
  log 'assistant reconciliation queued'
}

restore_if_needed() {
  if [[ -n "$(best_session)" ]]; then
    log 'layout restore skipped: real sessions already exist'
    reconcile_assistants
    return
  fi
  # Lock per server, shared by concurrent Kitty launches. A timed-out restore
  # retains ownership through its runner so another launch cannot start it twice.
  local socket_key lock_dir owner elapsed=0 pane_id command
  socket_key="$("$TMUX_BIN" display-message -p '#{socket_path}' | cksum | awk '{print $1}')"
  lock_dir="$LOG_DIR/kitty-restore-$socket_key.lock"
  while ! mkdir "$lock_dir" 2>/dev/null; do
    if [[ -n "$(best_session)" ]]; then return; fi
    owner="$(head -1 "$lock_dir/pid" 2>/dev/null || true)"
    if [[ "$owner" =~ ^[0-9]+$ ]] && ! kill -0 "$owner" 2>/dev/null; then
      rm -rf "$lock_dir"
      continue
    fi
    # Allow the creator time to publish its PID; a missing PID after the bounded
    # wait is reported rather than deleting a possibly live competing lock.
    if (( elapsed >= RESTORE_TIMEOUT_SECONDS )); then
      log 'restore timeout waiting for another Kitty startup; attaching fallback'
      return
    fi
    sleep 1; elapsed=$((elapsed + 1))
  done
  printf '%s\n' "$$" > "$lock_dir/pid"
  if [[ -n "$(best_session)" ]]; then rm -rf "$lock_dir"; return; fi
  configure_cold_server
  if [[ ! -x "$RESTORE_SCRIPT" ]]; then
    log "restore skipped: missing executable $RESTORE_SCRIPT"
    rm -rf "$lock_dir"
    return
  fi
  if [[ -n "$(best_session)" ]]; then rm -rf "$lock_dir"; return; fi

  log "restore starting: full saved layout via $RESTORE_SCRIPT"
  # %q quotes paths/arguments for zsh as well as bash. Bash itself executes the
  # restore, eliminating zsh's read-only `status` variable and similar hazards.
  printf -v command '%q %q --restore-runner %q' /bin/bash "$ENTRY_PATH" "$lock_dir"
  pane_id="$("$TMUX_BIN" new-window -d -P -F '#{pane_id}' -t "=$BOOTSTRAP_SESSION" -n restore-layout "$command")" || {
    log 'restore failed: could not create restore window'
    rm -rf "$lock_dir"
    return
  }

  elapsed=0
  while [[ ! -f "$lock_dir/done" ]]; do
    if ! "$TMUX_BIN" list-panes -a -F '#{pane_id} #{pane_dead}' 2>/dev/null | grep -qx "$pane_id 0"; then
      [[ -f "$lock_dir/done" ]] && break
      log 'restore window disappeared before completion; attaching fallback'
      rm -rf "$lock_dir"
      return
    fi
    if (( elapsed >= RESTORE_TIMEOUT_SECONDS )); then
      # Do not kill a running restore: later sessions may still be recovering.
      log "restore timeout after ${RESTORE_TIMEOUT_SECONDS}s; restore continues in background"
      return
    fi
    sleep 1; elapsed=$((elapsed + 1))
  done
  log "restore finished status=$(head -1 "$lock_dir/done")"
  rm -rf "$lock_dir"
  # Only remove our temporary session after recovery and runner completion.
  if [[ -n "$(best_session)" ]]; then
    "$TMUX_BIN" kill-session -t "=$BOOTSTRAP_SESSION" 2>/dev/null || true
  fi
}

configure_cold_server() {
  # continuum checks this window while its plugin is loaded. Temporarily close
  # it so it cannot launch a second restore alongside Kitty's guarded runner.
  local continuum_delay
  continuum_delay="$("$TMUX_BIN" show-options -gqv @continuum-restore-max-delay 2>/dev/null || true)"
  "$TMUX_BIN" set-option -g @continuum-restore-max-delay 0
  "$TMUX_BIN" source-file "$HOME/.tmux.conf" >> "$LOG_FILE" 2>&1 || true
  if [[ -n "$continuum_delay" ]]; then
    "$TMUX_BIN" set-option -g @continuum-restore-max-delay "$continuum_delay"
  else
    "$TMUX_BIN" set-option -gu @continuum-restore-max-delay
  fi
  load_assistant_resurrect
}

# A live server already has its configuration/plugins. Do not reload them on
# every GUI launch (that could also retrigger continuum's automatic restore).
if [[ -n "$(best_session)" ]]; then
  restore_if_needed
  attach_best
  exit $?
fi

# Atomic creation handles concurrent first launches. Avoid loading ~/.tmux.conf
# implicitly on server creation: Kitty owns this cold restore, not continuum.
"$TMUX_BIN" -f /dev/null new-session -d -s "$BOOTSTRAP_SESSION" -c "$HOME" 2>/dev/null || true
restore_if_needed
attach_best
