#!/usr/bin/env bash
# Lightweight pre-copy-mode logger. Keep this fast: it runs on mouse-wheel events.
# It must never return non-zero to tmux, otherwise tmux shows noisy run-shell errors.
set -u

REAL_TMUX="${TMUX_REAL:-/opt/homebrew/opt/tmux/bin/tmux}"
LOG_DIR="${TMUX_AUDIT_DIR:-$HOME/.local/state/tmux-audit}"
LOG="$LOG_DIR/copy-mode-enter.log"
MAX_BYTES=$((10 * 1024 * 1024))

mkdir -p "$LOG_DIR"
if [ -f "$LOG" ] && [ "$(wc -c < "$LOG" 2>/dev/null || echo 0)" -gt "$MAX_BYTES" ]; then
  mv "$LOG" "$LOG.$(date '+%Y%m%dT%H%M%S').old" 2>/dev/null || true
fi

trigger="${1:-unknown}"
target="${2:-}"
shift 2 2>/dev/null || true
copy_args=("$@")

safe_name() { printf '%s' "$1" | tr -c 'A-Za-z0-9_.-' '_'; }
append_log() {
  # Single append; no heavy locking on the wheel hot path. A rare interleaved log
  # line is less harmful than making scrolling laggy.
  cat >> "$LOG" 2>/dev/null || true
}

if [ -z "$target" ]; then
  target="$($REAL_TMUX display-message -p '#{pane_id}' 2>/dev/null || true)"
fi

now="$(date '+%Y-%m-%d %H:%M:%S%z')"
server="$($REAL_TMUX display-message -p 'pid=#{pid} version=#{version} socket=#{socket_path}' 2>/dev/null || true)"
client="$($REAL_TMUX display-message -p 'client=#{client_name} tty=#{client_tty} session=#{client_session} last=#{client_last_session}' 2>/dev/null || true)"
pane="$($REAL_TMUX list-panes -a -F '#{pane_id}|#{session_name}:#{window_index}.#{pane_index}|history=#{history_size}|cmd=#{pane_current_command}|pid=#{pane_pid}|title=#{pane_title}|cwd=#{pane_current_path}|active=#{pane_active}|mode=#{pane_in_mode}:#{pane_mode}' 2>/dev/null | awk -F'|' -v id="$target" '$1 == id {print; found=1} END {exit found?0:1}' || true)"
clients="$($REAL_TMUX list-clients -F '#{client_name}@#{client_tty}:session=#{session_name}:active=#{client_active}:pid=#{client_pid}' 2>/dev/null | paste -sd ',' - || true)"
pane_mode="$($REAL_TMUX display-message -p -t "$target" '#{pane_in_mode}:#{pane_mode}' 2>/dev/null || true)"

# If tmux already considers the pane in a mode, do not call copy-mode again.
if [ -n "$pane_mode" ] && [ "${pane_mode%%:*}" = "1" ]; then
  {
    printf '[%s] trigger=%q target=%q skipped=pane-already-in-mode mode=%q args=' "$now" "$trigger" "$target" "$pane_mode"
    printf '%q ' "${copy_args[@]}"
    printf '\n  server: %s\n  invoking-client: %s\n  pane: %s\n  clients: %s\n' "$server" "$client" "${pane:-not-found}" "$clients"
  } | append_log
  exit 0
fi

# Very short per-pane guard: only protects against truly simultaneous run-shells.
# No cooldown/throttle here.
lock="$LOG_DIR/copy-mode.$(safe_name "${target:-current}").lock"
if ! mkdir "$lock" 2>/dev/null; then
  {
    printf '[%s] trigger=%q target=%q skipped=copy-mode-lock-held args=' "$now" "$trigger" "$target"
    printf '%q ' "${copy_args[@]}"
    printf '\n  server: %s\n  invoking-client: %s\n  pane: %s\n  clients: %s\n' "$server" "$client" "${pane:-not-found}" "$clients"
  } | append_log
  exit 0
fi
trap 'rmdir "$lock" 2>/dev/null || true' EXIT INT TERM

{
  printf '[%s] trigger=%q target=%q args=' "$now" "$trigger" "$target"
  printf '%q ' "${copy_args[@]}"
  printf '\n  server: %s\n  invoking-client: %s\n  pane: %s\n  clients: %s\n' "$server" "$client" "${pane:-not-found}" "$clients"
} | append_log

if [ -n "$target" ]; then
  "$REAL_TMUX" copy-mode "${copy_args[@]}" -t "$target" >/dev/null 2>&1 || true
else
  "$REAL_TMUX" copy-mode "${copy_args[@]}" >/dev/null 2>&1 || true
fi

exit 0
