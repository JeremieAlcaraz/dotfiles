#!/usr/bin/env bash
# Serialize tmux-resurrect saves and reject state-only/corrupt snapshots.
# tmux-continuum launches save.sh in the background and releases its own lock
# immediately; with slow pane capture this can overlap saves that share the
# same second-based filename and leave files containing only `state\t...`.
set -u

REAL_SAVE="${TMUX_RESURRECT_REAL_SAVE:-$HOME/.config/tmux/plugins/tmux-resurrect/scripts/save.sh}"
RESURRECT_DIR="${TMUX_RESURRECT_DIR:-$HOME/.tmux/resurrect}"
STATE_DIR="${TMUX_STATE_DIR:-$HOME/.local/state/tmux}"
LOCK_DIR="${TMPDIR:-/tmp}/tmux-resurrect-save.$(id -u).lock"
LOG_FILE="$RESURRECT_DIR/safe-save.log"
FAIL_COUNT_FILE="$STATE_DIR/resurrect-save-failures"
ALERT_STAMP_FILE="$STATE_DIR/resurrect-save-alert-last"
NOTIFY_SCRIPT="${TMUX_NOTIFY_SCRIPT:-$HOME/.config/tmux/scripts/tmux-notify.sh}"
BOOTSTRAP_SESSION_REGEX="${TMUX_RESURRECT_BOOTSTRAP_SESSION_REGEX:-^(__kitty_restore_bootstrap|__ghostty_restore_bootstrap)$}"
ALERT_THRESHOLD="${TMUX_RESURRECT_ALERT_THRESHOLD:-2}"
ALERT_INTERVAL_SECONDS="${TMUX_RESURRECT_ALERT_INTERVAL_SECONDS:-900}"
mkdir -p "$RESURRECT_DIR" "$STATE_DIR"

# tmux replaces tabs in format output with underscores when launched from a
# minimal non-UTF-8 environment (for example watchdog/continuum background
# jobs). tmux-resurrect uses tab-delimited records, so force a UTF-8 ctype
# before calling upstream save.sh.
export LC_CTYPE="${LC_CTYPE:-UTF-8}"

log() { printf '[%s] %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$*" >> "$LOG_FILE"; }
resolve_link() {
  local link="$1" target
  target=$(readlink "$link" 2>/dev/null || true)
  [ -z "$target" ] && return 1
  case "$target" in /*) printf '%s\n' "$target" ;; *) printf '%s\n' "$(dirname "$link")/$target" ;; esac
}
has_layout() {
  local file="$1"
  [ -f "$file" ] || return 1
  awk -F '\t' -v denied="$BOOTSTRAP_SESSION_REGEX" '
    ($1 == "pane" || $1 == "window") && $2 !~ denied { found = 1; exit }
    END { exit(found ? 0 : 1) }
  ' "$file" 2>/dev/null
}
line_count() { [ -f "$1" ] && wc -l < "$1" | tr -d ' ' || printf '0'; }
first_line_summary() {
  local file="$1"
  [ -f "$file" ] || { printf 'missing'; return 0; }
  head -1 "$file" 2>/dev/null | tr '\t' '_' | cut -c 1-160
}
current_fail_count() {
  if [ -f "$FAIL_COUNT_FILE" ]; then
    tr -dc '0-9' < "$FAIL_COUNT_FILE" | head -c 10
  else
    printf '0'
  fi
}
reset_fail_count() {
  printf '0\n' > "$FAIL_COUNT_FILE"
}
increment_fail_count() {
  local count
  count=$(current_fail_count)
  count=$(( ${count:-0} + 1 ))
  printf '%s\n' "$count" > "$FAIL_COUNT_FILE"
  printf '%s\n' "$count"
}
tmux_context() {
  local server_pid socket client_session client_last_session session_count window_count pane_count
  server_pid=$(tmux display-message -p '#{pid}' 2>/dev/null || true)
  socket=$(tmux display-message -p '#{socket_path}' 2>/dev/null || true)
  client_session=$(tmux display-message -p '#{client_session}' 2>/dev/null || true)
  client_last_session=$(tmux display-message -p '#{client_last_session}' 2>/dev/null || true)
  session_count=$(tmux list-sessions 2>/dev/null | wc -l | tr -d ' ' || true)
  window_count=$(tmux list-windows -a 2>/dev/null | wc -l | tr -d ' ' || true)
  pane_count=$(tmux list-panes -a 2>/dev/null | wc -l | tr -d ' ' || true)
  printf 'server_pid=%s socket=%s client_session=%s client_last_session=%s sessions=%s windows=%s panes=%s' \
    "${server_pid:-unknown}" "${socket:-unknown}" "${client_session:-unknown}" "${client_last_session:-unknown}" \
    "${session_count:-unknown}" "${window_count:-unknown}" "${pane_count:-unknown}"
}
should_alert() {
  local failures="$1" now last
  [ "$failures" -ge "$ALERT_THRESHOLD" ] || return 1
  now=$(date +%s)
  last=0
  [ -f "$ALERT_STAMP_FILE" ] && last=$(tr -dc '0-9' < "$ALERT_STAMP_FILE" | head -c 20)
  last=${last:-0}
  [ $(( now - last )) -ge "$ALERT_INTERVAL_SECONDS" ] || return 1
  printf '%s\n' "$now" > "$ALERT_STAMP_FILE"
  return 0
}
notify_bad_save() {
  local failures="$1" new_name="$2" restored_last="$3" new_file="$4" status="$5" context="$6"
  local lines summary title body
  lines=$(line_count "$new_file")
  summary=$(first_line_summary "$new_file")
  title="tmux-resurrect saves are failing"
  body="Rejected tmux-resurrect snapshot after ${failures} consecutive failure(s).
status=${status}
rejected=${new_name:-none}
restored_last=${restored_last:-none}
lines=${lines}
first_line=${summary}
${context}

Recommended: run ~/.config/tmux/scripts/tmux-snapshot-json.sh, inspect ~/.tmux/resurrect/safe-save.log, and avoid closing tmux until a valid last-good exists."

  log "ALERT failures=$failures new=${new_name:-none} restored_last=${restored_last:-none} lines=$lines summary=$(printf '%q' "$summary") $context"
  if [ -x "$NOTIFY_SCRIPT" ]; then
    "$NOTIFY_SCRIPT" "$title" "$body" "critical" >/dev/null 2>&1 || log "WARN notify script failed path=$NOTIFY_SCRIPT"
  else
    tmux display-message -d 15000 "⚠️ $title ($failures failures)" 2>/dev/null || true
    log "WARN notify script missing path=$NOTIFY_SCRIPT"
  fi
}

acquired=0
for _ in $(seq 1 120); do
  if mkdir "$LOCK_DIR" 2>/dev/null; then acquired=1; break; fi
  # Break stale locks after 5 minutes.
  if [ -d "$LOCK_DIR" ] && [ $(( $(date +%s) - $(stat -f %m "$LOCK_DIR" 2>/dev/null || echo 0) )) -gt 300 ]; then
    rmdir "$LOCK_DIR" 2>/dev/null || true
  fi
  sleep 1
done
if [ "$acquired" -ne 1 ]; then
  log "SKIP could not acquire lock"
  exit 0
fi
trap 'rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT INT TERM

prev_last=$(readlink "$RESURRECT_DIR/last" 2>/dev/null || true)
prev_good=$(readlink "$RESURRECT_DIR/last-good" 2>/dev/null || true)

# Run the upstream save. It uses @resurrect-dir; tmux.conf pins that to RESURRECT_DIR.
"$REAL_SAVE" "$@"
status=$?

new_last=$(readlink "$RESURRECT_DIR/last" 2>/dev/null || true)
new_file=""
[ -n "$new_last" ] && new_file=$(resolve_link "$RESURRECT_DIR/last" || true)

if [ "$status" -eq 0 ] && [ -n "$new_file" ] && has_layout "$new_file"; then
  ln -fs "$(basename "$new_file")" "$RESURRECT_DIR/last-good"
  reset_fail_count
  log "OK file=$(basename "$new_file")"
  exit 0
fi

# Bad save: restore previous known-good pointers and leave the bad artifact for forensics.
if [ -n "$prev_last" ]; then ln -fs "$prev_last" "$RESURRECT_DIR/last"; fi
if [ -n "$prev_good" ]; then ln -fs "$prev_good" "$RESURRECT_DIR/last-good"; fi
failures=$(increment_fail_count)
context=$(tmux_context)
log "BAD status=$status failures=$failures new=${new_last:-none} restored_last=${prev_last:-none} lines=$(line_count "$new_file") summary=$(printf '%q' "$(first_line_summary "$new_file")") $context"
if should_alert "$failures"; then
  notify_bad_save "$failures" "${new_last:-none}" "${prev_last:-none}" "$new_file" "$status" "$context"
fi
exit 0
