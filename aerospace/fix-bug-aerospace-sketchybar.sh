#!/usr/bin/env bash
set -u

PLIST="$HOME/Library/LaunchAgents/com.jeremie.sketchybar.plist"
GUI_DOMAIN="gui/$(id -u)"
LABEL="com.jeremie.sketchybar"
SERVICE="${GUI_DOMAIN}/${LABEL}"

if [[ ! -f "$PLIST" ]]; then
  echo "❌ Plist introuvable: $PLIST" >&2
  exit 1
fi

service_exists() {
  launchctl print "$SERVICE" >/dev/null 2>&1
}

# Mode safe: si le service existe déjà, on ne le retire PAS.
if service_exists; then
  launchctl enable "$SERVICE" >/dev/null 2>&1 || true
  if launchctl kickstart -k "$SERVICE" >/dev/null 2>&1; then
    echo "✅ SketchyBar restart OK (service déjà chargé)"
    exit 0
  fi
  echo "⚠️ Service présent mais kickstart a échoué, tentative de re-bootstrap…" >&2
fi

# Si absent (ou kickstart KO), on tente bootstrap direct.
if launchctl bootstrap "$GUI_DOMAIN" "$PLIST" >/dev/null 2>&1; then
  launchctl enable "$SERVICE" >/dev/null 2>&1 || true
  launchctl kickstart -k "$SERVICE" >/dev/null 2>&1 || true
  echo "✅ SketchyBar bootstrap + restart OK"
  exit 0
fi

# Fallback: on force un cycle bootout/bootstrap.
launchctl bootout "$SERVICE" >/dev/null 2>&1 || true
if launchctl bootstrap "$GUI_DOMAIN" "$PLIST" >/dev/null 2>&1; then
  launchctl enable "$SERVICE" >/dev/null 2>&1 || true
  launchctl kickstart -k "$SERVICE" >/dev/null 2>&1 || true
  echo "✅ SketchyBar restart OK (fallback bootout/bootstrap)"
  exit 0
fi

echo "❌ Impossible de relancer $LABEL" >&2
echo "   Diagnostic: launchctl print $SERVICE" >&2
launchctl print "$SERVICE" 2>&1 | tail -n 40 >&2 || true
exit 1
