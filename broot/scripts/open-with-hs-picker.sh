#!/usr/bin/env bash

set -euo pipefail

if [[ $# -lt 1 ]]; then
  exit 0
fi

file="$1"

hs_bin="$(command -v hs || true)"
if [[ -n "${hs_bin}" ]]; then
  file_b64="$(printf '%s' "${file}" | base64 | tr -d '\n')"
  "${hs_bin}" -q -c "if brootOpenPickerFromBase64 then brootOpenPickerFromBase64('${file_b64}') end" >/dev/null 2>&1 &
  disown || true
  exit 0
fi

app_path="$(osascript <<'APPLESCRIPT'
try
  set selectedApp to choose application with prompt "Open file with:"
  POSIX path of selectedApp
on error number -128
  return ""
end try
APPLESCRIPT
)"

if [[ -z "${app_path}" ]]; then
  exit 0
fi

open -a "${app_path}" "${file}"
