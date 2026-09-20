#!/usr/bin/env bash
# Legacy filename kept for aerospace.toml. Synchronize in place, never reload.
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=aerospace/aerospace-login-healer.sh
source "$SCRIPT_DIR/aerospace-login-healer.sh"

startup_sync() {
  [[ "$(active_profile)" == aerospace ]] || return 0
  [[ -n "$TIMEOUT_BIN" ]] || return 0
  local attempt
  for attempt in 1 2 3 4 5 6; do
    if aerospace_ready && sync_sketchybar; then return 0; fi
    sleep 2
  done
  log 'startup bar sync deferred; no running process restarted'
}
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then startup_sync; fi
