#!/usr/bin/env bash
# Reproduce copy-mode entry in an isolated ASAN tmux server by replaying the
# scrollback from a production pane. This does not touch the default tmux socket
# except for read-only capture-pane/display-message calls against the source pane.
set -euo pipefail

TMUX_ASAN_BIN="${TMUX_ASAN_BIN:-~/code/_lab/tmux-3.6b-asan/build-asan/tmux}"
LAB_SOCKET="${TMUX_ASAN_SOCKET:-tmux-asan-lab}"
CONF="${TMUX_ASAN_CONF:-$HOME/.config/tmux/tmux.asan.conf}"
LOG_DIR="${TMUX_ASAN_LOG_DIR:-$HOME/.local/state/tmux-asan}"
CAPTURE_DIR="$LOG_DIR/captures"
SOURCE_TMUX="${SOURCE_TMUX:-tmux}"
TARGET="${1:-}"
ITERATIONS="${TMUX_ASAN_ITERATIONS:-6}"
WAIT_AFTER_REPLAY="${TMUX_ASAN_WAIT_AFTER_REPLAY:-1.5}"

usage() {
  cat <<'EOF'
Usage: tmux-asan-repro-from-pane.sh <source-pane-target>

Examples:
  tmux-asan-repro-from-pane.sh work:4.0
  TMUX_ASAN_ITERATIONS=20 tmux-asan-repro-from-pane.sh work:8.0

Captures source pane scrollback, replays it in isolated ASAN tmux socket, then
runs copy-mode repeatedly. ASAN reports are written under ~/.local/state/tmux-asan/.
EOF
}

if [ -z "$TARGET" ] || [ "$TARGET" = "-h" ] || [ "$TARGET" = "--help" ]; then
  usage
  exit 0
fi
if [ ! -x "$TMUX_ASAN_BIN" ]; then
  echo "missing ASAN tmux binary: $TMUX_ASAN_BIN" >&2
  exit 1
fi
mkdir -p "$LOG_DIR" "$CAPTURE_DIR"

export ASAN_OPTIONS="${ASAN_OPTIONS:-abort_on_error=1:detect_leaks=0:halt_on_error=1:log_path=$LOG_DIR/asan}"
export MallocNanoZone=0

source_meta="$($SOURCE_TMUX display-message -p -t "$TARGET" '#{pane_id}|#{session_name}:#{window_index}.#{pane_index}|#{history_size}|#{pane_current_command}|#{pane_pid}|#{pane_title}|#{pane_current_path}' 2>/dev/null || true)"
if [ -z "$source_meta" ]; then
  echo "source pane not found: $TARGET" >&2
  exit 1
fi
IFS='|' read -r source_pane source_label history_size current_command pane_pid pane_title pane_cwd <<<"$source_meta"
case "$history_size" in (*[!0-9]*|'') history_size=0 ;; esac
stamp="$(date '+%Y%m%dT%H%M%S')"
safe_label="$(printf '%s' "$source_label-$pane_title" | tr -c 'A-Za-z0-9_.-' '_')"
capture="$CAPTURE_DIR/$stamp-$safe_label.capture"
report="$LOG_DIR/repro-$stamp-$safe_label.log"

{
  echo "# tmux ASAN repro $stamp"
  echo "source=$source_meta"
  echo "asan_bin=$TMUX_ASAN_BIN"
  echo "socket=$LAB_SOCKET"
  echo "conf=$CONF"
  echo "asan_options=$ASAN_OPTIONS"
  echo "iterations=$ITERATIONS"
} > "$report"

# Capture with styles and joins so the ASAN pane receives something close to
# what tmux has stored in the production grid.
$SOURCE_TMUX capture-pane -e -J -p -S -"$history_size" -t "$TARGET" > "$capture"
python3 "$HOME/.config/tmux/scripts/tmux-copy-mode-analyze.py" "$capture" >> "$report" 2>&1 || true

# Start isolated ASAN server if needed.
if ! "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" has-session -t asan 2>/dev/null; then
  "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" -f "$CONF" new-session -d -s asan -c "${pane_cwd:-$HOME}" \
    "printf 'ASAN tmux lab. Reports: %s\\n' '$LOG_DIR'; exec /bin/zsh"
fi

window_name="repro-${safe_label:0:32}"
# shellcheck disable=SC2016
cmd="printf 'Replaying capture from %s (%s lines)\\n' '$TARGET' '$history_size'; cat '$capture'; printf '\\n--- replay complete; sleeping ---\\n'; exec sleep 86400"
"$TMUX_ASAN_BIN" -L "$LAB_SOCKET" new-window -d -n "$window_name" -c "${pane_cwd:-$HOME}" "$cmd"
lab_target="asan:$("$TMUX_ASAN_BIN" -L "$LAB_SOCKET" display-message -p '#{window_index}' 2>/dev/null)"
# The new window may not be current if display-message raced; find by exact name.
lab_target="$({ "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" list-windows -t asan -F '#{window_index}|#{window_name}' | awk -F'|' -v n="$window_name" '$2==n {print "asan:"$1; found=1} END {exit found?0:1}'; } || echo "$lab_target")"

echo "lab_target=$lab_target" >> "$report"
echo "capture=$capture" >> "$report"
echo "report=$report" >> "$report"

sleep "$WAIT_AFTER_REPLAY"

status=0
for i in $(seq 1 "$ITERATIONS"); do
  echo "copy-mode iteration=$i target=$lab_target" >> "$report"
  if ! "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" copy-mode -e -t "$lab_target" >>"$report" 2>&1; then
    echo "copy-mode command failed at iteration=$i" >> "$report"
    status=2
    break
  fi
  sleep 0.15
  "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" send-keys -t "$lab_target" -X cancel >>"$report" 2>&1 || true
  sleep 0.10
  if ! "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" has-session -t asan 2>/dev/null; then
    echo "ASAN tmux server exited at iteration=$i" >> "$report"
    status=3
    break
  fi
done

latest_asan="$(ls -t "$LOG_DIR"/asan.* 2>/dev/null | head -1 || true)"
if [ -n "$latest_asan" ]; then
  echo "latest_asan=$latest_asan" >> "$report"
  echo "ASAN report found: $latest_asan"
  status=4
fi

echo "Repro report: $report"
echo "Capture: $capture"
echo "Lab attach: $TMUX_ASAN_BIN -L $LAB_SOCKET attach -t asan"
exit "$status"
