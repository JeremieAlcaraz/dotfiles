#!/usr/bin/env bash
# aerotoggle — mettre AeroSpace de côté à la demande (démo, partage d'écran…)
#
#   aerotoggle.sh pause   → bascule pause / reprise (mode doux, par défaut)
#   aerotoggle.sh hard    → bascule arrêt complet / redémarrage
#   aerotoggle.sh status  → état en une ligne
#
# Mode doux : `aerospace enable off`. Le processus reste vivant, donc le healer
#   ne relance rien et SketchyBar garde son serveur. Les fenêtres cachées
#   reviennent à l'écran. Les raccourcis AeroSpace sont coupés : on reprend
#   par Raycast.
# Mode dur : on coupe dans l'ordre le healer, l'agent AeroSpace puis
#   SketchyBar (son provider appelle `aerospace` et pourrait le relancer).
#   Au redémarrage, ordre inverse, et SketchyBar est resynchronisé sur place
#   via reload-sketchybar-when-ready.sh (pas de --reload).
#
# La dernière ligne affichée sert de HUD dans Raycast.

set -uo pipefail
PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export PATH

# Ne PAS utiliser ~/.local/bin/aerospace : ce wrapper relance l'application.
AEROSPACE_CLI="/opt/homebrew/bin/aerospace"
SKETCHYBAR_CLI="/opt/homebrew/bin/sketchybar"
GUI="gui/$(id -u)"
LA="$HOME/Library/LaunchAgents"

AEROSPACE_LABEL="com.nikitabobko.aerospace"
SKETCHYBAR_LABEL="com.jeremie.sketchybar"
HEALER_LABEL="com.jeremie.aerospace-login-healer"
SYNC_SCRIPT="$HOME/.config/aerospace/reload-sketchybar-when-ready.sh"

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/wm-switcher"
PROFILE_FILE="$STATE_DIR/active-profile"
PAUSED_FILE="$STATE_DIR/aerospace-paused"   # mode doux actif
STOPPED_FILE="$STATE_DIR/aerospace-stopped" # mode dur actif
mkdir -p "$STATE_DIR"

TIMEOUT_BIN="$(command -v timeout 2>/dev/null || command -v gtimeout 2>/dev/null || true)"

ae() { # CLI AeroSpace bornée dans le temps
  if [[ -n "$TIMEOUT_BIN" ]]; then "$TIMEOUT_BIN" -k 1 5 "$AEROSPACE_CLI" "$@"; else "$AEROSPACE_CLI" "$@"; fi
}
running() { pgrep -x "$1" >/dev/null 2>&1; }
ready() { ae list-workspaces --focused >/dev/null 2>&1; }
loaded() { launchctl print "$GUI/$1" >/dev/null 2>&1; }

boot_in() { # charge un agent s'il ne l'est pas, puis le démarre sans le tuer
  local label="$1" plist="$LA/$1.plist"
  loaded "$label" || launchctl bootstrap "$GUI" "$plist" >/dev/null 2>&1 || true
  launchctl kickstart "$GUI/$label" >/dev/null 2>&1 || true
}
boot_out() { launchctl bootout "$GUI/$1" >/dev/null 2>&1 || true; }

sync_bar() { [[ -x "$SYNC_SCRIPT" || -f "$SYNC_SCRIPT" ]] && (/bin/bash "$SYNC_SCRIPT" >/dev/null 2>&1 &); }

guard_profile() {
  local p="aerospace"
  [[ -f "$PROFILE_FILE" ]] && p="$(tr -d '[:space:]' < "$PROFILE_FILE")"
  if [[ "$p" != "aerospace" ]]; then
    echo "Profil WM actif : $p — AeroSpace non concerné"
    exit 0
  fi
}

# ---------- mode doux ----------
pause_toggle() {
  if [[ -f "$STOPPED_FILE" ]] || ! running AeroSpace; then
    hard_start; return
  fi
  if [[ -f "$PAUSED_FILE" ]]; then
    ae enable on >/dev/null 2>&1 || { echo "⚠️ Reprise impossible"; return 1; }
    rm -f "$PAUSED_FILE"
    sync_bar
    echo "🟢 AeroSpace réactivé"
  else
    ae enable off >/dev/null 2>&1 || { echo "⚠️ Pause impossible"; return 1; }
    : > "$PAUSED_FILE"
    echo "⏸️ AeroSpace en pause — fenêtres libres"
  fi
}

# ---------- mode dur ----------
hard_stop() {
  boot_out "$HEALER_LABEL"      # 1. plus personne pour relancer
  boot_out "$AEROSPACE_LABEL"   # 2. l'agent AeroSpace (KeepAlive éventuel)
  killall AeroSpace >/dev/null 2>&1 || true
  for _ in {1..20}; do running AeroSpace || break; sleep 0.25; done
  boot_out "$SKETCHYBAR_LABEL"  # 3. la barre interroge `aerospace`
  killall sketchybar >/dev/null 2>&1 || true
  rm -f "$PAUSED_FILE"; : > "$STOPPED_FILE"

  sleep 2
  if running AeroSpace; then
    echo "⚠️ AeroSpace relancé par autre chose (login item ?)"
    return 1
  fi
  echo "⏹️ AeroSpace + SketchyBar arrêtés"
}

hard_start() {
  boot_in "$AEROSPACE_LABEL"
  for _ in {1..40}; do ready && break; sleep 0.5; done
  if ! ready; then
    echo "⚠️ AeroSpace ne répond pas après 20 s"
    return 1
  fi
  ae enable on >/dev/null 2>&1 || true
  boot_in "$SKETCHYBAR_LABEL"
  "$SKETCHYBAR_CLI" --bar hidden=off drawing=on >/dev/null 2>&1 || true
  sync_bar
  boot_in "$HEALER_LABEL"       # en dernier : tout est déjà sain
  rm -f "$STOPPED_FILE" "$PAUSED_FILE"
  echo "🟢 AeroSpace + SketchyBar relancés"
}

hard_toggle() {
  if [[ -f "$STOPPED_FILE" ]] || ! running AeroSpace; then hard_start; else hard_stop; fi
}

status() {
  if [[ -f "$STOPPED_FILE" ]] || ! running AeroSpace; then echo "⏹️ AeroSpace arrêté"
  elif [[ -f "$PAUSED_FILE" ]]; then echo "⏸️ AeroSpace en pause"
  else echo "🟢 AeroSpace actif"; fi
}

guard_profile
case "${1:-pause}" in
  pause)  pause_toggle ;;
  hard)   hard_toggle ;;
  stop)   hard_stop ;;
  start)  hard_start ;;
  status) status ;;
  *) echo "usage: aerotoggle.sh [pause|hard|stop|start|status]"; exit 1 ;;
esac
