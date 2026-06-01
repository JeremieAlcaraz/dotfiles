#!/usr/bin/env bash
# Lightweight tmux wrapper: logs who calls tmux, especially destructive commands.
set -u
# Prefer the stable keg. /opt/homebrew/opt/tmux currently points at HEAD
# next-3.7, which repeatedly crashes in copy-mode on macOS 26.1.
REAL_TMUX="${TMUX_REAL:-/opt/homebrew/Cellar/tmux/3.6a/bin/tmux}"
LOG_DIR="${TMUX_AUDIT_DIR:-$HOME/.local/state/tmux-audit}"
mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/invocations.log"
if [ -f "$LOG" ] && [ "$(wc -c < "$LOG" 2>/dev/null || echo 0)" -gt 10485760 ]; then
  mv "$LOG" "$LOG.$(date '+%Y%m%dT%H%M%S').old" 2>/dev/null || true
fi

now() { date '+%Y-%m-%d %H:%M:%S%z'; }
cmd="${1:-}"
interesting=0
case "$cmd" in
  kill-server|kill-session|kill-window|kill-pane|detach-client|new-session|attach-session|switch-client|move-window|source-file) interesting=1 ;;
esac

# Always log a compact line. Add process tree for destructive calls.
{
  printf '[%s] cwd=%q ppid=%s pid=%s tty=%q args=' "$(now)" "$PWD" "$PPID" "$$" "$(tty 2>/dev/null || true)"
  printf '%q ' "$@"
  printf '\n'
  if [ "$interesting" = 1 ]; then
    echo '  process tree:'
    p="$PPID"
    depth=0
    while [ -n "$p" ] && [ "$p" != "0" ] && [ "$depth" -lt 8 ]; do
      ps -p "$p" -o pid=,ppid=,lstart=,command= 2>/dev/null | sed 's/^/    /'
      p=$(ps -p "$p" -o ppid= 2>/dev/null | tr -d ' ')
      depth=$((depth + 1))
    done
  fi
} >> "$LOG" 2>&1

exec "$REAL_TMUX" "$@"
