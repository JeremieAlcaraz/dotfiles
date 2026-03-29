#!/usr/bin/env bash

set -euo pipefail

GLOBAL_SOCKET="${NVIM_GLOBAL_SOCKET:-$HOME/.local/share/nvim-sockets/global.sock}"

usage() {
  cat <<'EOF'
nvim-sockets: inspect and clean Neovim sockets

Usage:
  nvim-sockets status <socket>
  nvim-sockets clean <socket>
  nvim-sockets serverlist [nvr]
  nvim-sockets global start [nvim]
  nvim-sockets global attach [nvr]
  nvim-sockets global open [nvr] <file>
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

global_start() {
  local nvim_bin="${1:-nvim}"

  mkdir -p "$(dirname "$GLOBAL_SOCKET")"
  clean_socket "$GLOBAL_SOCKET" >/dev/null

  if is_live_socket "$GLOBAL_SOCKET"; then
    printf 'global socket already live: %s\n' "$GLOBAL_SOCKET"
    return 0
  fi

  printf 'starting global Neovim socket: %s\n' "$GLOBAL_SOCKET"
  exec "$nvim_bin" --listen "$GLOBAL_SOCKET"
}

global_attach() {
  local nvr_bin="${1:-nvr}"

  exec "$nvr_bin" --servername "$GLOBAL_SOCKET" --remote
}

global_open() {
  local nvr_bin="${1:-nvr}"
  local target_file="${2:-}"

  [[ -n "$target_file" ]] || { usage; exit 1; }
  exec "$nvr_bin" --servername "$GLOBAL_SOCKET" --remote "$target_file"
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
    global)
      case "${2:-}" in
        start)
          [[ $# -le 3 ]] || { usage; exit 1; }
          global_start "${3:-nvim}"
          ;;
        attach)
          [[ $# -le 3 ]] || { usage; exit 1; }
          global_attach "${3:-nvr}"
          ;;
        open)
          [[ $# -ge 4 ]] || { usage; exit 1; }
          global_open "${3:-nvr}" "${4:-}"
          ;;
        -h|--help|"")
          usage
          ;;
        *)
          usage
          exit 1
          ;;
      esac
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

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
