#!/usr/bin/env bash

set -euo pipefail

state_dir="${HOME}/.cache"
state_file="${state_dir}/borders-ghostty-guard-state"
mkdir -p "${state_dir}"

focused_app="$(aerospace list-windows --focused --format '%{app-name}' 2>/dev/null || true)"

if [ "${focused_app}" = "Ghostty" ]; then
  mode="ghostty"
else
  mode="normal"
fi

prev_mode="$(cat "${state_file}" 2>/dev/null || true)"
if [ "${prev_mode}" = "${mode}" ]; then
  exit 0
fi

if [ "${mode}" = "ghostty" ]; then
  borders style=round width=6.0 active_color=0x00000000 inactive_color=0x00000000 blacklist='Ghostty,ghostty'
else
  borders style=round width=6.0 active_color='gradient(top_left=0xfff72585,bottom_right=0xff4cc9f0)' inactive_color=0x00000000 blacklist='Ghostty,ghostty'
fi

printf '%s' "${mode}" > "${state_file}"
