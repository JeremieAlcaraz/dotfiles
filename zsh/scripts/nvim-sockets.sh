#!/usr/bin/env bash

set -euo pipefail

usage() {
  cat <<'EOF'
nvim-sockets: inspect and clean Neovim sockets

Usage:
  nvim-sockets status <socket>
  nvim-sockets clean <socket>
  nvim-sockets serverlist <nvr>
EOF
}

is_live_socket() {
  local socket="$1"

  [[ -S "$socket" ]] || return 1

  if command -v lsof >/dev/null 2>&1; then
    lsof "$socket" >/dev/null 2>&1
    return $?
  fi

  return 0
}

socket_status() {
  local socket="$1"

  if [[ ! -e "$socket" ]]; then
    printf 'absent\n'
    return 0
  fi

  if [[ -S "$socket" ]] && is_live_socket "$socket"; then
    printf 'live\n'
    return 0
  fi

  if [[ -S "$socket" ]]; then
    printf 'stale\n'
    return 0
  fi

  printf 'present\n'
}

clean_socket() {
  local socket="$1"
  local status

  status=$(socket_status "$socket")
  if [[ "$status" == "stale" ]]; then
    rm -f "$socket"
    printf 'removed stale socket: %s\n' "$socket"
    return 0
  fi

  printf 'kept %s socket: %s\n' "$status" "$socket"
}

serverlist() {
  local nvr_bin="${1:-nvr}"

  "$nvr_bin" --serverlist
}

main() {
  local command="${1:-}"

  case "$command" in
    status)
      [[ $# -eq 2 ]] || { usage; exit 1; }
      socket_status "$2"
      ;;
    clean)
      [[ $# -eq 2 ]] || { usage; exit 1; }
      clean_socket "$2"
      ;;
    serverlist)
      [[ $# -ge 1 ]] || { usage; exit 1; }
      serverlist "${2:-nvr}"
      ;;
    -h|--help|"")
      usage
      ;;
    *)
      usage
      exit 1
      ;;
  esac
}

main "$@"
