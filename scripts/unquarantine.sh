#!/usr/bin/env bash
# ─────────────────────────────────────────────
#  unquarantine — remove macOS quarantine flag
#  deps: gum (brew install gum)
# ─────────────────────────────────────────────

set -euo pipefail

GUM=$(command -v gum 2>/dev/null) || { echo "gum not found — brew install gum"; exit 1; }

# ── Palette ───────────────────────────────────
C_PINK=212
C_PURPLE=135
C_GRAY=241
C_GREEN=76
C_RED=196

# ── Header ────────────────────────────────────
echo
"$GUM" style \
  --foreground "$C_PINK" \
  --border rounded \
  --border-foreground "$C_PURPLE" \
  --padding "0 3" \
  --margin "0 1" \
  "🔓  Unquarantine App" \
  "   Supprime le flag quarantaine macOS"
echo

# ── Relative time ─────────────────────────────
_reltime() {
  local diff=$(( $(date +%s) - $1 ))
  if   (( diff < 60 ));     then printf "à l'instant"
  elif (( diff < 3600 ));   then printf "il y a %dmin"  $(( diff / 60 ))
  elif (( diff < 86400 ));  then printf "il y a %dh"    $(( diff / 3600 ))
  elif (( diff < 604800 )); then printf "il y a %dj"    $(( diff / 86400 ))
  else                           printf "il y a %dsem"  $(( diff / 604800 ))
  fi
}

# ── Collect apps sorted by date added ────────
# 1 mdls batch call + Python date parsing = ~0.2s pour 300+ apps
# Arrays: LABELS (displayed) | PATHS (resolved)
declare -a LABELS=()
declare -a PATHS=()

i=0
while IFS='|' read -r epoch app_path; do
  app_name=$(basename "$app_path")
  if (( i < 5 )); then
    rel=$(_reltime "$epoch")
    LABELS+=("$(printf '★  %-36s %s' "$app_name" "($rel)")")
  else
    LABELS+=("$(printf '   %s' "$app_name")")
  fi
  PATHS+=("$app_path")
  (( i++ )) || true
done < <(
  python3 - <<'PYEOF'
import subprocess, os
from datetime import datetime

apps = sorted(
    [f'/Applications/{a}' for a in os.listdir('/Applications') if a.endswith('.app')]
)
result = subprocess.run(
    ['mdls', '-name', 'kMDItemDateAdded', '-raw'] + apps,
    capture_output=True
)
dates = result.stdout.split(b'\x00')

pairs = []
for app, raw in zip(apps, dates):
    s = raw.decode(errors='ignore').strip()
    if not s or s == '(null)':
        continue
    try:
        dt = datetime.strptime(s, '%Y-%m-%d %H:%M:%S %z')
        pairs.append((int(dt.timestamp()), app))
    except ValueError:
        pass

pairs.sort(reverse=True)
for epoch, app in pairs:
    print(f'{epoch}|{app}')
PYEOF
)

if [[ ${#LABELS[@]} -eq 0 ]]; then
  "$GUM" style --foreground "$C_RED" "  ✗  Aucune app trouvée dans /Applications"
  exit 1
fi

# ── Picker ────────────────────────────────────
"$GUM" style \
  --foreground "$C_GRAY" \
  --margin "0 2" \
  "★ = récentes    ↑↓ naviguer    tape pour filtrer toutes les apps"

SELECTED=$(
  printf '%s\n' "${LABELS[@]}" \
  | "$GUM" filter \
      --placeholder "Rechercher parmi ${#LABELS[@]} apps..." \
      --prompt "  ❯ " \
      --indicator "→" \
      --indicator.foreground "$C_PINK" \
      --match.foreground "$C_PINK" \
      --prompt.foreground "$C_PURPLE" \
      --height 12 \
      --no-limit
) || {
  echo
  "$GUM" style --foreground "$C_GRAY" "  Annulé."
  echo
  exit 0
}

# ── Resolve path ──────────────────────────────
APP_PATH=""
for i in "${!LABELS[@]}"; do
  if [[ "${LABELS[$i]}" == "$SELECTED" ]]; then
    APP_PATH="${PATHS[$i]}"
    break
  fi
done

if [[ -z "$APP_PATH" ]]; then
  "$GUM" style --foreground "$C_RED" "  ✗  App introuvable."
  exit 1
fi

APP_NAME=$(basename "$APP_PATH")
echo

# ── Confirmation ──────────────────────────────
"$GUM" style \
  --border normal \
  --border-foreground "$C_PURPLE" \
  --padding "0 2" \
  --margin "0 1" \
  "  App  : $APP_NAME" \
  "  Path : $APP_PATH" \
  "  Cmd  : sudo xattr -r -d com.apple.quarantine"
echo

"$GUM" confirm \
  --prompt.foreground "$C_PURPLE" \
  --selected.background "$C_PINK" \
  --unselected.foreground "$C_GRAY" \
  "  Supprimer la quarantaine ?" || {
  echo
  "$GUM" style --foreground "$C_GRAY" "  Annulé."
  echo
  exit 0
}

echo

# ── Execute ───────────────────────────────────
if "$GUM" spin \
    --spinner dot \
    --spinner.foreground "$C_PINK" \
    --title "  Suppression du flag quarantaine..." \
    -- sudo xattr -r -d com.apple.quarantine "$APP_PATH"
then
  echo
  "$GUM" style \
    --foreground "$C_GREEN" \
    --border rounded \
    --border-foreground "$C_GREEN" \
    --padding "0 2" \
    --margin "0 1" \
    "  ✓  $APP_NAME est maintenant débloquée !"
else
  echo
  "$GUM" style \
    --foreground "$C_RED" \
    --border rounded \
    --border-foreground "$C_RED" \
    --padding "0 2" \
    --margin "0 1" \
    "  ✗  Échec — vérifiez les permissions sudo."
  exit 1
fi
echo
