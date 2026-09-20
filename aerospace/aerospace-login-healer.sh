#!/usr/bin/env bash
# Passive health checks. Never terminate a running WM to repair a failed probe.
set -euo pipefail
PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export PATH
HOME_DIR="${HOME:-~}"
STATE_FILE="${XDG_STATE_HOME:-${HOME_DIR}/.local/state}/wm-switcher/active-profile"
LOCK_DIR="${TMPDIR:-/tmp}/com.jeremie.aerospace-login-healer.lock"
# Do NOT use ~/.local/bin/aerospace: that wrapper auto-launches the application.
AEROSPACE_CLI="/opt/homebrew/bin/aerospace"
AEROSPACE_APP="/Applications/AeroSpace.app"
AEROSPACE_CONFIG="${HOME_DIR}/.config/aerospace/aerospace.toml"
AEROSPACE_LABEL="com.nikitabobko.aerospace"
SKETCHYBAR_CLI="/opt/homebrew/bin/sketchybar"
SKETCHYBAR_LABEL="com.jeremie.sketchybar"
TIMEOUT_BIN="$(command -v timeout 2>/dev/null || command -v gtimeout 2>/dev/null || true)"
PROBE_OUTPUT=""

log() { printf '%s [aerospace-login-healer] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }
active_profile() {
  if [[ -f "$STATE_FILE" ]]; then tr -d '[:space:]' < "$STATE_FILE"; else printf aerospace; fi
}
running() { /usr/bin/pgrep -x "$1" >/dev/null 2>&1; }
# Bound runtime AND termination; fail closed if timeout is unavailable.
probe() {
  local started=$SECONDS rc
  if [[ -z "$TIMEOUT_BIN" ]]; then
    log 'timeout unavailable; skipping checks and recovery'
    return 125
  fi
  if PROBE_OUTPUT="$("$TIMEOUT_BIN" -k 1 5 "$@" 2>&1)"; then return 0; else rc=$?; fi
  # Limit diagnostic output; never query/log window titles.
  log "probe failed rc=$rc duration=$((SECONDS-started))s command=$1 ${2:-} detail=${PROBE_OUTPUT:0:500}"
  return "$rc"
}
aerospace_ready() { probe "$AEROSPACE_CLI" list-workspaces --all; }

start_missing() {
  local process="$1" label="$2" service rc
  service="gui/$(id -u)/$2"
  # Recheck immediately before launch; kickstart WITHOUT -k is non-destructive.
  if running "$process"; then log "$process already running; not launching"; return 0; fi
  if probe launchctl print "$service"; then
    log "starting absent $process through $label (no kill)"
    probe launchctl kickstart "$service"
    return $?
  else
    rc=$?
    # 113 = missing service. A timeout is not proof that the job is absent.
    if [[ "$rc" != 113 ]]; then return "$rc"; fi
  fi
  if [[ "$process" == AeroSpace ]]; then
    if running AeroSpace; then return 0; fi
    # One launch authority only: LaunchServices is a fallback for an absent job.
    log 'AeroSpace job unavailable; opening application without activation'
    probe /usr/bin/defaults write bobko.aerospace 'NSStatusItem VisibleCC Item-0' -bool true || return
    probe /usr/bin/open -g -a "$AEROSPACE_APP" --args --config-path "$AEROSPACE_CONFIG"
  else
    log "$process job unavailable; manual recovery required"
    return 1
  fi
}

sync_sketchybar() {
  local workspace display
  if ! running sketchybar; then start_missing sketchybar "$SKETCHYBAR_LABEL" || return 1; fi
  probe "$SKETCHYBAR_CLI" --query bar || return 1
  probe "$AEROSPACE_CLI" list-workspaces --focused || return 1
  workspace="$PROBE_OUTPUT"
  probe "$AEROSPACE_CLI" list-monitors --focused --format '%{monitor-id}' || return 1
  display="$PROBE_OUTPUT"
  [[ -n "$workspace" && -n "$display" ]] || return 1
  # Existing six workspace items refresh in-place. No --reload, no kickstart -k.
  probe "$SKETCHYBAR_CLI" --trigger aerospace_workspace_change \
    "FOCUSED_WORKSPACE=$workspace" "FOCUSED_DISPLAY=$display"
}

main() {
  [[ "$(active_profile)" == aerospace ]] || return 0
  if [[ -z "$TIMEOUT_BIN" || ! -x "$AEROSPACE_CLI" ]]; then
    log 'required CLI/timeout missing; no recovery performed'
    return 0
  fi
  mkdir "$LOCK_DIR" 2>/dev/null || return 0
  trap 'rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT
  local attempt
  # Allow startup/wake and short stalls to settle. Preserve the live WM always.
  for attempt in 1 2 3; do
    if aerospace_ready; then
      if (( attempt > 1 )); then
        log "probe recovered on attempt $attempt; WM untouched"
        sync_sketchybar || log 'bar sync deferred; no restart of a running bar'
      fi
      return 0
    fi
    if (( attempt < 3 )); then sleep 5; fi
  done
  if running AeroSpace; then
    log '3 failed probes but AeroSpace still exists; preserving workspace; manual investigation required'
    return 0
  fi
  start_missing AeroSpace "$AEROSPACE_LABEL" || return 1
  for attempt in 1 2 3 4 5 6; do
    sleep 5
    if aerospace_ready; then
      log 'absent AeroSpace recovered'
      sync_sketchybar || log 'bar sync deferred; no restart of a running bar'
      return 0
    fi
  done
  log 'AeroSpace still unavailable after bounded recovery; no further launch attempted'
  return 1
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then main "$@"; fi
