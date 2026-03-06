#!/usr/bin/env bash

set -euo pipefail

if [[ $# -lt 1 ]]; then
  exit 0
fi

file="$1"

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
