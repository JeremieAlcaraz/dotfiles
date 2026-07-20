#!/usr/bin/env bash
# Stress the gridguard v2 allocation tracking on an isolated tmux socket.
set -euo pipefail

TMUX_BIN="${TMUX_GRIDGUARD_BIN:-$HOME/.local/src/tmux-3.6a-gridguard-src/build/tmux}"
SOCKET="${TMUX_GRIDGUARD_TEST_SOCKET:-gridguard-v2-test-$$}"
ITERATIONS="${TMUX_GRIDGUARD_TEST_ITERATIONS:-120}"
INITIAL_LINES="${TMUX_GRIDGUARD_TEST_LINES:-15000}"
LOG_ROOT="${TMUX_GRIDGUARD_TEST_LOG_DIR:-$HOME/.local/state/tmux-gridguard-v2}"
RUN_DIR="$LOG_ROOT/$(date '+%Y%m%dT%H%M%S')-$$"
CONF="$RUN_DIR/tmux.conf"
TARGET="stress:0.0"

if [ ! -x "$TMUX_BIN" ]; then
  echo "missing tmux binary: $TMUX_BIN" >&2
  exit 1
fi
case "$ITERATIONS:$INITIAL_LINES" in
  *[!0-9:]*|:*|*:) echo "iterations and line count must be integers" >&2; exit 2 ;;
esac

mkdir -p "$RUN_DIR"
cat > "$CONF" <<'EOF'
set -g history-limit 50000
set -g default-terminal tmux-256color
set -g mouse on
set -g remain-on-exit on
set -g status off
EOF

cleanup() {
  "$TMUX_BIN" -L "$SOCKET" kill-server >/dev/null 2>&1 || true
}
trap cleanup EXIT INT TERM

cd "$RUN_DIR"
"$TMUX_BIN" -vv -L "$SOCKET" -f "$CONF" new-session -d -s stress -x 140 -y 45 /bin/zsh
"$TMUX_BIN" -L "$SOCKET" send-keys -t "$TARGET" \
  "python3 -c 'import sys; [sys.stdout.write(f\"initial-{i:05d} lorem ipsum dolor sit amet\\n\") for i in range($INITIAL_LINES)]'" Enter

# Wait for the initial producer to return to the shell.
for _ in $(seq 1 100); do
  [ "$("$TMUX_BIN" -L "$SOCKET" display-message -p -t "$TARGET" '#{pane_current_command}')" = "zsh" ] && break
  sleep 0.05
done

for i in $(seq 1 "$ITERATIONS"); do
  "$TMUX_BIN" -L "$SOCKET" copy-mode -e -t "$TARGET"
  "$TMUX_BIN" -L "$SOCKET" send-keys -t "$TARGET" -X -N 7 scroll-up
  "$TMUX_BIN" -L "$SOCKET" send-keys -t "$TARGET" -X cancel

  # Exercise the exact crash path from tmux-2026-07-20-142419.ips.
  "$TMUX_BIN" -L "$SOCKET" send-keys -t "$TARGET" "printf '\\033[3J'" Enter
  "$TMUX_BIN" -L "$SOCKET" send-keys -t "$TARGET" \
    "python3 -c 'print(\"iteration-$i output line\n\" * 80, end=\"\")'" Enter

  # Exercise the command path as well as the CSI ED 3 input path.
  "$TMUX_BIN" -L "$SOCKET" clear-history -t "$TARGET"
  "$TMUX_BIN" -L "$SOCKET" resize-window -t stress -x "$((120 + i % 40))" -y "$((35 + i % 15))"

  if ! "$TMUX_BIN" -L "$SOCKET" has-session -t stress 2>/dev/null; then
    echo "tmux server exited at iteration $i" >&2
    exit 3
  fi
done

"$TMUX_BIN" -L "$SOCKET" list-panes -a -F \
  'target=#{session_name}:#{window_index}.#{pane_index} history=#{history_size} size=#{pane_width}x#{pane_height}' \
  > "$RUN_DIR/final-state.txt"

if grep -R "gridguard:" "$RUN_DIR"/tmux-*.log > "$RUN_DIR/gridguard-events.txt" 2>/dev/null; then
  echo "gridguard quarantines recorded:"
  cat "$RUN_DIR/gridguard-events.txt"
else
  : > "$RUN_DIR/gridguard-events.txt"
fi

printf 'PASS gridguard v2 stress iterations=%s initial_lines=%s\n' "$ITERATIONS" "$INITIAL_LINES"
echo "Logs: $RUN_DIR"
