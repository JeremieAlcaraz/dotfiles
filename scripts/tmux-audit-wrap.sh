#!/usr/bin/env bash
# Lightweight tmux wrapper: logs who calls tmux, especially destructive commands.
set -u
# Prefer the local tmux 3.6a gridguard build. tmux 3.6a/3.6b can crash in
# copy-mode on macOS with libmalloc invalid-free in grid_clear_lines after
# window_copy_clone_screen; this build skips invalid grid-line frees instead of
# aborting the whole server. Override with TMUX_REAL for A/B tests.
REAL_TMUX="${TMUX_REAL:-$HOME/.local/opt/tmux-3.6a-gridguard/bin/tmux}"
LOG_DIR="${TMUX_AUDIT_DIR:-$HOME/.local/state/tmux-audit}"
mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/invocations.log"
if [ -f "$LOG" ] && [ "$(wc -c < "$LOG" 2>/dev/null || echo 0)" -gt 10485760 ]; then
  mv "$LOG" "$LOG.$(date '+%Y%m%dT%H%M%S').old" 2>/dev/null || true
fi

now() { date '+%Y-%m-%d %H:%M:%S%z'; }

version="$($REAL_TMUX -V 2>/dev/null || true)"
case "$version" in
  *next*|*HEAD*)
    printf '[%s] refusing unstable tmux runtime=%q real_tmux=%q args=' "$(now)" "$version" "$REAL_TMUX" >> "$LOG"
    printf '%q ' "$@" >> "$LOG"
    printf '\n' >> "$LOG"
    printf 'Refusing unstable tmux runtime: %s (%s)\n' "$version" "$REAL_TMUX" >&2
    exit 1
    ;;
esac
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
