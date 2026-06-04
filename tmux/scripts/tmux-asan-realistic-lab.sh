#!/usr/bin/env bash
# Start an isolated tmux 3.6b ASAN server with windows matching recent crash
# suspects from the production copy-mode log. By default it opens shells in the
# same directories; pass --with-pi to launch `pi` in each window for a more
# realistic but heavier reproduction session.
set -euo pipefail

TMUX_ASAN_BIN="${TMUX_ASAN_BIN:-~/code/_lab/tmux-3.6b-asan/build-asan/tmux}"
LAB_SOCKET="${TMUX_ASAN_SOCKET:-tmux-asan-realistic}"
CONF="${TMUX_ASAN_CONF:-$HOME/.config/tmux/tmux.asan.conf}"
LOG_DIR="${TMUX_ASAN_LOG_DIR:-$HOME/.local/state/tmux-asan}"
COPY_LOG="${TMUX_AUDIT_DIR:-$HOME/.local/state/tmux-audit}/copy-mode-enter.log"
WINDOW_LIMIT="${TMUX_ASAN_WINDOW_LIMIT:-8}"
WITH_PI=0
RESET=0

if [ -n "${TMUX:-}" ]; then
  echo "Note: running from inside the normal tmux; unsetting TMUX so the isolated ASAN server can attach." >&2
  unset TMUX
fi

for arg in "$@"; do
  case "$arg" in
    --with-pi) WITH_PI=1 ;;
    --reset) RESET=1 ;;
    -h|--help)
      cat <<'EOF'
Usage: tmux-asan-realistic-lab.sh [--reset] [--with-pi]

Creates an isolated ASAN tmux server using recent production copy-mode crash/log
contexts. It never uses the default tmux socket.

Options:
  --reset    kill any existing ASAN realistic server before recreating it
  --with-pi  run `pi` in each suspect cwd instead of opening an idle shell

Environment:
  TMUX_ASAN_WINDOW_LIMIT=8
  TMUX_ASAN_SOCKET=tmux-asan-realistic
  TMUX_ASAN_LOG_DIR=~/.local/state/tmux-asan
EOF
      exit 0 ;;
    *) echo "unknown arg: $arg" >&2; exit 2 ;;
  esac
done

if [ ! -x "$TMUX_ASAN_BIN" ]; then
  echo "missing ASAN tmux binary: $TMUX_ASAN_BIN" >&2
  exit 1
fi
mkdir -p "$LOG_DIR"
export ASAN_OPTIONS="${ASAN_OPTIONS:-abort_on_error=1:detect_leaks=0:halt_on_error=1:log_path=$LOG_DIR/asan-realistic}"
export MallocNanoZone=0

if [ "$RESET" = 1 ]; then
  "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" kill-server 2>/dev/null || true
fi

if "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" has-session -t asan-real 2>/dev/null; then
  echo "ASAN realistic lab already running. Attach with:"
  echo "  $TMUX_ASAN_BIN -L $LAB_SOCKET attach -t asan-real"
  exec "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" attach -t asan-real
fi

manifest="$LOG_DIR/realistic-lab-$(date '+%Y%m%dT%H%M%S').tsv"
{
  echo -e "title\tcwd\thistory\tcmd\tpane\tsource"
  if [ -f "$COPY_LOG" ]; then
    # Parse newest first, keep one per cwd/title pair.
    tac "$COPY_LOG" | awk -v limit="$WINDOW_LIMIT" '
      /trigger=wheel/ {
        title=$0; cwd=$0; hist=$0; cmd=$0; pane=$0;
        sub(/^.* title=/, "", title); sub(/ cwd=.*$/, "", title);
        sub(/^.* cwd=/, "", cwd); sub(/ client=.*$/, "", cwd);
        sub(/^.* history=/, "", hist); sub(/ cmd=.*$/, "", hist);
        sub(/^.* cmd=/, "", cmd); sub(/ pid=.*$/, "", cmd);
        sub(/^.* pane=/, "", pane); sub(/ history=.*$/, "", pane);
        key=title "\034" cwd;
        if (cwd != "" && !seen[key]++ && count < limit) {
          print title "\t" cwd "\t" hist "\t" cmd "\t" pane "\tcopy-log";
          count++;
        }
      }'
  fi
} > "$manifest"

# Fallback if the copy log could not be parsed.
if [ "$(wc -l < "$manifest" | tr -d ' ')" -le 1 ]; then
  cat >> "$manifest" <<'EOF'
content	~/code/pkm/content	0	pi		fallback
lk-list	~/code/chromes-extensions/lk-list	0	pi		fallback
book-sprout	~/code/book-sprout	0	pi		fallback
j12z-content-os-lab	~/Downloads/j12z-content-os-lab	0	pi		fallback
EOF
fi

first_cwd="$(awk -F'\t' 'NR==2 {print $2}' "$manifest")"
[ -d "$first_cwd" ] || first_cwd="$HOME"
"$TMUX_ASAN_BIN" -L "$LAB_SOCKET" -f "$CONF" new-session -d -s asan-real -n overview -c "$first_cwd" \
  "printf 'ASAN realistic tmux lab\\nmanifest: %s\\nASAN logs: %s/asan-realistic.*\\nwith_pi: %s\\n\\nUse wheel scroll/copy-mode here to reproduce.\\n' '$manifest' '$LOG_DIR' '$WITH_PI'; exec /bin/zsh"

created=0
while IFS=$'\t' read -r title cwd hist cmd pane source; do
  [ "$title" = "title" ] && continue
  [ -d "$cwd" ] || continue
  safe_title="$(printf '%s' "${title:-repro}" | tr -c 'A-Za-z0-9_.-' '-' | cut -c1-40)"
  if [ "$WITH_PI" = 1 ]; then
    run_cmd="printf 'ASAN pi repro: %s\\nsource=%s history=%s pane=%s\\n' '$title' '$source' '$hist' '$pane'; exec pi"
  else
    run_cmd="printf 'ASAN shell repro: %s\\nsource=%s history=%s pane=%s\\nRun pi manually here if desired, then wheel-scroll into copy-mode.\\n' '$title' '$source' '$hist' '$pane'; exec /bin/zsh"
  fi
  "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" new-window -d -t asan-real -n "$safe_title" -c "$cwd" "$run_cmd"
  created=$((created + 1))
done < "$manifest"

"$TMUX_ASAN_BIN" -L "$LAB_SOCKET" select-window -t asan-real:1 2>/dev/null || true

echo "Created ASAN realistic lab windows=$created"
echo "Manifest: $manifest"
echo "Attach: $TMUX_ASAN_BIN -L $LAB_SOCKET attach -t asan-real"
echo "ASAN logs: $LOG_DIR/asan-realistic.*"
exec "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" attach -t asan-real
