#!/usr/bin/env bash

set -euo pipefail

focused="$(aerospace list-windows --focused --format '%{app-name}|%{window-layout}' 2>/dev/null || true)"
[ -n "${focused}" ] || exit 0

app_name="${focused%%|*}"
layout="${focused##*|}"

if [ "${app_name}" != "Ghostty" ]; then
  exit 0
fi

if [ "${layout}" != "floating" ]; then
  aerospace layout floating
fi
