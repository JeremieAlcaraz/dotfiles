#!/usr/bin/env bash
# Open an ASAN lab pane in the cwd from the last copy-mode crash log when possible.
set -euo pipefail
LOG="${TMUX_AUDIT_DIR:-$HOME/.local/state/tmux-audit}/copy-mode-enter.log"
TMUX_ASAN_BIN="${TMUX_ASAN_BIN:-~/code/_lab/tmux-3.6b-asan/build-asan/tmux}"
LAB_SOCKET="${TMUX_ASAN_SOCKET:-tmux-asan-lab}"
if [ ! -f "$LOG" ]; then echo "missing $LOG" >&2; exit 1; fi
last=$(grep 'trigger=wheel' "$LOG" | tail -1)
echo "last wheel log: $last"
cwd=$(printf '%s\n' "$last" | sed -n 's/.* cwd=\([^ ]*\) client=.*/\1/p')
title=$(printf '%s\n' "$last" | sed -n 's/.* title=\(.*\) cwd=.*/\1/p')
[ -n "$cwd" ] || cwd="$PWD"
mkdir -p "$cwd" 2>/dev/null || true
if ! "$TMUX_ASAN_BIN" -L "$LAB_SOCKET" has-session -t asan 2>/dev/null; then
  echo "Start the lab first: ~/.config/tmux/scripts/tmux-asan-lab.sh" >&2
  exit 1
fi
"$TMUX_ASAN_BIN" -L "$LAB_SOCKET" new-window -n "${title:-repro}" -c "$cwd" \
  "printf 'ASAN repro cwd=%s\\nRun the same app/command here, build scrollback, then wheel-scroll into copy-mode.\\nASAN logs: ~/.local/state/tmux-asan/asan.*\\n' '$cwd'; exec /bin/zsh"
"$TMUX_ASAN_BIN" -L "$LAB_SOCKET" attach-session -t asan
