#!/usr/bin/env bash
# Persistent tmux watchdog: records server lifecycle, state snapshots, and nearby macOS logs when tmux disappears.
set -u
REAL_TMUX="${TMUX_REAL:-/opt/homebrew/opt/tmux/bin/tmux}"
LOG_DIR="${TMUX_AUDIT_DIR:-$HOME/.local/state/tmux-audit}"
mkdir -p "$LOG_DIR"
EVENTS="$LOG_DIR/watchdog.log"
STATE="$LOG_DIR/last-state.txt"
LAST_PID_FILE="$LOG_DIR/last-pid"
LAST_HASH_FILE="$LOG_DIR/last-state.sha256"
LAST_SAVE_FILE="$LOG_DIR/last-resurrect-save"
MAX_EVENT_BYTES=$((25 * 1024 * 1024))

rotate_events_if_needed() {
  if [ -f "$EVENTS" ] && [ "$(wc -c < "$EVENTS" 2>/dev/null || echo 0)" -gt "$MAX_EVENT_BYTES" ]; then
    mv "$EVENTS" "$EVENTS.$(date '+%Y%m%dT%H%M%S').old" 2>/dev/null || true
  fi
}

log() {
  rotate_events_if_needed
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S%z')" "$*" >> "$EVENTS"
}

snapshot() {
  {
    echo "# snapshot $(date '+%Y-%m-%d %H:%M:%S%z')"
    echo "## tmux server"
    "$REAL_TMUX" display-message -p 'pid=#{pid} version=#{version} start=#{start_time} socket=#{socket_path}' 2>&1 || true
    echo "## sessions"
    "$REAL_TMUX" list-sessions -F '#{session_name} windows=#{session_windows} attached=#{session_attached} created=#{session_created_string}' 2>&1 || true
    echo "## windows"
    "$REAL_TMUX" list-windows -a -F '#{session_name}:#{window_index}:#{window_name} active=#{window_active} panes=#{window_panes} path=#{pane_current_path} cmd=#{pane_current_command}' 2>&1 || true
    echo "## clients"
    "$REAL_TMUX" list-clients -F '#{client_tty} session=#{session_name} active=#{client_active} pid=#{client_pid} name=#{client_name}' 2>&1 || true
  } > "$STATE.tmp"
  mv "$STATE.tmp" "$STATE"
}

capture_forensics() {
  local tag ts out
  ts=$(date '+%Y%m%dT%H%M%S')
  tag="$LOG_DIR/forensics-$ts"
  mkdir -p "$tag"
  log "SERVER_GONE previous_pid=$1 forensics=$tag"
  ps auxww > "$tag/ps-aux.txt" 2>&1 || true
  pgrep -af tmux > "$tag/pgrep-tmux.txt" 2>&1 || true
  ls -la /private/tmp/tmux-$(id -u) > "$tag/tmux-sockets.txt" 2>&1 || true
  cp "$STATE" "$tag/last-state.txt" 2>/dev/null || true
  tail -300 "$LOG_DIR/invocations.log" > "$tag/invocations-tail.log" 2>/dev/null || true
  atuin search --limit 80 --format '{time} {directory} {command}' '' > "$tag/atuin-recent.txt" 2>/dev/null || true
  log show --last 3m --style compact --predicate 'process CONTAINS[c] "tmux" OR eventMessage CONTAINS[c] "tmux" OR eventMessage CONTAINS[c] "SIGKILL" OR eventMessage CONTAINS[c] "killed" OR eventMessage CONTAINS[c] "memorystatus" OR eventMessage CONTAINS[c] "jetsam"' > "$tag/unified-log.txt" 2>&1 || true
}

log "watchdog start real_tmux=$REAL_TMUX"
while true; do
  if "$REAL_TMUX" list-sessions >/dev/null 2>&1; then
    pid=$("$REAL_TMUX" display-message -p '#{pid}' 2>/dev/null || true)
    last_pid=$(cat "$LAST_PID_FILE" 2>/dev/null || true)
    if [ -n "$pid" ] && [ "$pid" != "$last_pid" ]; then
      log "SERVER_UP pid=$pid previous_pid=${last_pid:-none}"
      ps -p "$pid" -o pid=,ppid=,lstart=,etime=,command= >> "$EVENTS" 2>/dev/null || true
      echo "$pid" > "$LAST_PID_FILE"
    fi

    snapshot
    # Do not include the volatile snapshot timestamp in the state hash, or the
    # watchdog reports STATE_CHANGED every poll even when tmux is unchanged.
    hash=$(sed '/^# snapshot /d' "$STATE" | shasum -a 256 | awk '{print $1}')
    last_hash=$(cat "$LAST_HASH_FILE" 2>/dev/null || true)
    if [ "$hash" != "$last_hash" ]; then
      log "STATE_CHANGED hash=$hash"
      cat "$STATE" >> "$EVENTS"
      echo "$hash" > "$LAST_HASH_FILE"
    fi

    # Independent safety net: force a serialized tmux-resurrect save every 2 minutes.
    # Use the same resurrect dir as the main config and the safe wrapper; calling
    # upstream save.sh directly races with continuum and can create state-only files.
    now_s=$(date +%s)
    last_save=$(cat "$LAST_SAVE_FILE" 2>/dev/null || echo 0)
    save_script="$HOME/.config/tmux/scripts/tmux-resurrect-save-safe.sh"
    resurrect_dir="$HOME/.tmux/resurrect"
    if [ $((now_s - last_save)) -ge 120 ] && [ -x "$save_script" ]; then
      prev_last="$(readlink "$resurrect_dir/last" 2>/dev/null || true)"
      "$save_script" quiet >/dev/null 2>&1
      new_last="$(readlink "$resurrect_dir/last" 2>/dev/null || true)"
      new_file="$resurrect_dir/$new_last"
      if [ -f "$new_file" ] && grep -q '^window	' "$new_file" && grep -q '^pane	' "$new_file"; then
        echo "$now_s" > "$LAST_SAVE_FILE"
        log "RESURRECT_SAVE_OK file=$new_last"
      else
        [ -n "$prev_last" ] && ln -sfn "$prev_last" "$resurrect_dir/last"
        echo "$now_s" > "$LAST_SAVE_FILE"
        log "RESURRECT_SAVE_BAD file=${new_last:-none} restored_last=${prev_last:-none}"
      fi
    fi
  else
    last_pid=$(cat "$LAST_PID_FILE" 2>/dev/null || true)
    if [ -n "$last_pid" ]; then
      capture_forensics "$last_pid"
      : > "$LAST_PID_FILE"
    fi
  fi
  sleep 5
done
