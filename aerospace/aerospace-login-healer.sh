#!/usr/bin/env bash
set -euo pipefail

# Self-heal AeroSpace/SketchyBar after macOS login/reboot races.
#
# Why this exists:
# - AeroSpace can exit cleanly during login when macOS Accessibility/TCC is not
#   settled yet. launchd then sees exit code 0 and does not revive it.
# - SketchyBar may start before the AeroSpace server exists and keep stale state.
#
# Strategy:
# 1. Only act when the active WM profile expects AeroSpace.
# 2. Prefer the normal launchd label, but also launch via LaunchServices
#    (`open -a AeroSpace`) because that path reliably rehydrates TCC/app state.
# 3. Wait until the AeroSpace CLI server responds.
# 4. Restart/reload SketchyBar only after AeroSpace is actually ready.

PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export PATH

HOME_DIR="${HOME:-~}"
XDG_STATE_HOME="${XDG_STATE_HOME:-${HOME_DIR}/.local/state}"
STATE_FILE="${XDG_STATE_HOME}/wm-switcher/active-profile"
LOG_PREFIX="[aerospace-login-healer]"
LOCK_DIR="${TMPDIR:-/tmp}/com.jeremie.aerospace-login-healer.lock"

AEROSPACE_APP="${AEROSPACE_APP:-/Applications/AeroSpace.app}"
AEROSPACE_CONFIG="${AEROSPACE_CONFIG:-${HOME_DIR}/.config/aerospace/aerospace.toml}"
AEROSPACE_CLI="${AEROSPACE_CLI:-${HOME_DIR}/.local/bin/aerospace}"
[[ -x "$AEROSPACE_CLI" ]] || AEROSPACE_CLI="$(command -v aerospace 2>/dev/null || true)"
AEROSPACE_LABEL="${AEROSPACE_LABEL:-com.nikitabobko.aerospace}"
AEROSPACE_PLIST="${AEROSPACE_PLIST:-${HOME_DIR}/Library/LaunchAgents/${AEROSPACE_LABEL}.plist}"

SKETCHYBAR_CLI="${SKETCHYBAR_CLI:-/opt/homebrew/bin/sketchybar}"
SKETCHYBAR_LABEL="${SKETCHYBAR_LABEL:-com.jeremie.sketchybar}"
SKETCHYBAR_PLIST="${SKETCHYBAR_PLIST:-${HOME_DIR}/Library/LaunchAgents/${SKETCHYBAR_LABEL}.plist}"

MAX_WAIT_SECONDS="${AEROSPACE_HEALER_MAX_WAIT_SECONDS:-90}"
REOPEN_EVERY_SECONDS="${AEROSPACE_HEALER_REOPEN_EVERY_SECONDS:-15}"
INITIAL_DELAY_SECONDS="${AEROSPACE_HEALER_INITIAL_DELAY_SECONDS:-5}"
COMMAND_TIMEOUT_SECONDS="${AEROSPACE_HEALER_COMMAND_TIMEOUT_SECONDS:-5}"
DEFAULT_PROFILE="${AEROSPACE_HEALER_DEFAULT_PROFILE:-aerospace}"
TIMEOUT_BIN="$(command -v timeout 2>/dev/null || command -v gtimeout 2>/dev/null || true)"

log() {
  printf '%s %s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$LOG_PREFIX" "$*"
}

run_quiet() {
  # A stale AeroSpace socket can leave the CLI blocked forever. Bound every
  # health probe so the healer can continue to its recovery path.
  if [[ -n "$TIMEOUT_BIN" && "$COMMAND_TIMEOUT_SECONDS" =~ ^[0-9]+$ && "$COMMAND_TIMEOUT_SECONDS" -gt 0 ]]; then
    "$TIMEOUT_BIN" "$COMMAND_TIMEOUT_SECONDS" "$@" >/dev/null 2>&1
  else
    "$@" >/dev/null 2>&1
  fi
}

gui_domain() {
  printf 'gui/%s' "$(id -u)"
}

active_profile() {
  if [[ -f "$STATE_FILE" ]]; then
    tr -d '[:space:]' < "$STATE_FILE" 2>/dev/null || true
  else
    printf '%s' "$DEFAULT_PROFILE"
  fi
}

aerospace_ready() {
  [[ -n "$AEROSPACE_CLI" && -x "$AEROSPACE_CLI" ]] || return 1
  run_quiet "$AEROSPACE_CLI" list-workspaces --all
}

sketchybar_ready() {
  [[ -x "$SKETCHYBAR_CLI" ]] || return 1
  run_quiet "$SKETCHYBAR_CLI" --query bar
}

bootstrap_label_if_possible() {
  local label="$1"
  local plist="$2"
  local service
  service="$(gui_domain)/${label}"

  [[ -f "$plist" ]] || return 0

  # bootstrap is idempotent enough when errors are ignored; enable/kickstart makes
  # sure disabled or stale labels get a chance to run.
  launchctl bootstrap "$(gui_domain)" "$plist" >/dev/null 2>&1 || true
  launchctl enable "$service" >/dev/null 2>&1 || true
  launchctl kickstart -k "$service" >/dev/null 2>&1 || true
}

ensure_aerospace_status_item_visible() {
  # macOS 26.1 may terminate this menu-bar-only SwiftUI app immediately when
  # login restores its sole NSStatusItem as hidden. Make the scene visible
  # before launch; menu bar managers may hide it again once AeroSpace is ready.
  /usr/bin/defaults write bobko.aerospace 'NSStatusItem VisibleCC Item-0' -bool true >/dev/null 2>&1 || true
}

open_aerospace_app() {
  if [[ ! -d "$AEROSPACE_APP" ]]; then
    log "AeroSpace.app not found at ${AEROSPACE_APP}"
    return 1
  fi

  ensure_aerospace_status_item_visible

  if [[ -f "$AEROSPACE_CONFIG" ]]; then
    /usr/bin/open -a "$AEROSPACE_APP" --args --config-path "$AEROSPACE_CONFIG" >/dev/null 2>&1 || return 1
  else
    /usr/bin/open -a "$AEROSPACE_APP" >/dev/null 2>&1 || return 1
  fi
}

restart_sketchybar_after_aerospace_ready() {
  bootstrap_label_if_possible "$SKETCHYBAR_LABEL" "$SKETCHYBAR_PLIST"

  if [[ -x "$SKETCHYBAR_CLI" ]]; then
    "$SKETCHYBAR_CLI" --trigger aerospace_workspace_change \
      FOCUSED_WORKSPACE="$($AEROSPACE_CLI list-workspaces --focused 2>/dev/null || printf '')" \
      FOCUSED_DISPLAY="$($AEROSPACE_CLI list-monitors --focused 2>/dev/null | awk '{print $1}' || printf '')" \
      >/dev/null 2>&1 || true
    "$SKETCHYBAR_CLI" --reload >/dev/null 2>&1 || true
  fi

  if sketchybar_ready; then
    log "SketchyBar is reachable after AeroSpace recovery"
  else
    log "SketchyBar did not answer query after recovery; check ${HOME_DIR}/Library/Logs/SketchyBar"
  fi
}

main() {
  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    log "another healer run is active; exiting"
    exit 0
  fi
  trap 'rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT

  local profile
  profile="$(active_profile)"
  if [[ "$profile" != "aerospace" ]]; then
    log "active WM profile is '${profile:-unknown}', not aerospace; skipping"
    exit 0
  fi

  if [[ -z "$AEROSPACE_CLI" || ! -x "$AEROSPACE_CLI" ]]; then
    log "aerospace CLI not found; cannot heal"
    exit 1
  fi

  # Let Dock, WindowServer, TCC, and launchd settle after login.
  if [[ "$INITIAL_DELAY_SECONDS" =~ ^[0-9]+$ && "$INITIAL_DELAY_SECONDS" -gt 0 ]]; then
    sleep "$INITIAL_DELAY_SECONDS"
  fi

  if aerospace_ready; then
    log "AeroSpace server already ready; no recovery needed"
    exit 0
  fi

  log "AeroSpace server is not ready; attempting launchd + LaunchServices recovery"
  bootstrap_label_if_possible "$AEROSPACE_LABEL" "$AEROSPACE_PLIST"
  open_aerospace_app || log "open -a AeroSpace failed; will keep polling"

  local elapsed=0
  local last_open=0
  while (( elapsed < MAX_WAIT_SECONDS )); do
    if aerospace_ready; then
      log "AeroSpace server ready after ${elapsed}s"
      restart_sketchybar_after_aerospace_ready
      exit 0
    fi

    sleep 2
    elapsed=$((elapsed + 2))

    if (( elapsed - last_open >= REOPEN_EVERY_SECONDS )); then
      last_open="$elapsed"
      log "AeroSpace still not ready after ${elapsed}s; retrying open -a"
      open_aerospace_app || true
    fi
  done

  log "AeroSpace did not become ready after ${MAX_WAIT_SECONDS}s"
  /usr/bin/osascript -e 'display notification "AeroSpace ne redémarre pas automatiquement. Vérifie Accessibilité/TCC." with title "AeroSpace startup healer"' >/dev/null 2>&1 || true
  exit 1
}

main "$@"
