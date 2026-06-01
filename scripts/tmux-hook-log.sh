#!/usr/bin/env bash
set -u
LOG_DIR="${TMUX_AUDIT_DIR:-$HOME/.local/state/tmux-audit}"
SNAPSHOT_HOOK="${TMUX_SNAPSHOT_HOOK:-$HOME/.config/tmux/scripts/tmux-snapshot-hook.sh}"
mkdir -p "$LOG_DIR"
{
  printf '[%s] hook event=%q session=%q window=%q pane=%q client=%q pid=%q cwd=%q\n' \
    "$(date '+%Y-%m-%d %H:%M:%S%z')" \
    "${1:-}" "${2:-}" "${3:-}" "${4:-}" "${5:-}" "${6:-}" "${7:-}"
} >> "$LOG_DIR/hooks.log" 2>&1

# Best-effort JSON snapshot for restore diagnostics. Run it detached so tmux
# lifecycle hooks never block interaction or fail the original event.
if [ "${TMUX_AUDIT_SNAPSHOT:-1}" != "0" ] && [ -x "$SNAPSHOT_HOOK" ]; then
  "$SNAPSHOT_HOOK" "${1:-hook}" "${2:-}" "${3:-}" "${4:-}" >> "$LOG_DIR/hooks.log" 2>&1 &
fi
