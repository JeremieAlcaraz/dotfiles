#!/usr/bin/env bash
# Serialize tmux-resurrect saves and reject state-only/corrupt snapshots.
# tmux-continuum launches save.sh in the background and releases its own lock
# immediately; with slow pane capture this can overlap saves that share the
# same second-based filename and leave files containing only `state\t...`.
set -u

REAL_SAVE="${TMUX_RESURRECT_REAL_SAVE:-$HOME/.config/tmux/plugins/tmux-resurrect/scripts/save.sh}"
RESURRECT_DIR="${TMUX_RESURRECT_DIR:-$HOME/.tmux/resurrect}"
LOCK_DIR="${TMPDIR:-/tmp}/tmux-resurrect-save.$(id -u).lock"
LOG_FILE="$RESURRECT_DIR/safe-save.log"
mkdir -p "$RESURRECT_DIR"

log() { printf '[%s] %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$*" >> "$LOG_FILE"; }
resolve_link() {
  local link="$1" target
  target=$(readlink "$link" 2>/dev/null || true)
  [ -z "$target" ] && return 1
  case "$target" in /*) printf '%s\n' "$target" ;; *) printf '%s\n' "$(dirname "$link")/$target" ;; esac
}
has_layout() { [ -f "$1" ] && grep -qE '^(pane|window)' "$1" 2>/dev/null; }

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
  log "OK file=$(basename "$new_file")"
  exit 0
fi

# Bad save: restore previous known-good pointers and leave the bad artifact for forensics.
if [ -n "$prev_last" ]; then ln -fs "$prev_last" "$RESURRECT_DIR/last"; fi
if [ -n "$prev_good" ]; then ln -fs "$prev_good" "$RESURRECT_DIR/last-good"; fi
log "BAD status=$status new=${new_last:-none} restored_last=${prev_last:-none}"
exit 0
