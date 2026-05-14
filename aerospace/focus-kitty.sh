#!/usr/bin/env bash
set -euo pipefail

# Focus an already-open Kitty window without launching a new Kitty instance.
# Bound from AeroSpace as a global shortcut.

AEROSPACE="/opt/homebrew/bin/aerospace"
KITTY_BUNDLE_ID="net.kovidgoyal.kitty"

window_id="$($AEROSPACE list-windows --monitor all --app-bundle-id "$KITTY_BUNDLE_ID" --format '%{window-id}' | head -n 1 || true)"

if [ -z "$window_id" ]; then
  # Deliberately do nothing: the shortcut is for focusing an existing Kitty window,
  # not for opening Kitty and creating a Dock icon/window.
  exit 0
fi

exec "$AEROSPACE" focus --window-id "$window_id"
