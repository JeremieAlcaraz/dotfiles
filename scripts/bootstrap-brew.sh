#!/usr/bin/env bash
set -euo pipefail

DOTFILES_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BREWFILE_PATH="${DOTFILES_ROOT}/Brewfile"

log() {
  printf '[bootstrap-brew] %s\n' "$*"
}

ensure_homebrew() {
  if command -v brew >/dev/null 2>&1; then
    return
  fi

  log "Homebrew absent, installation en cours..."
  NONINTERACTIVE=1 /bin/bash -c \
    "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
}

eval_homebrew_shellenv() {
  local brew_bin=""

  if command -v brew >/dev/null 2>&1; then
    brew_bin="$(command -v brew)"
  elif [[ -x /opt/homebrew/bin/brew ]]; then
    brew_bin="/opt/homebrew/bin/brew"
  elif [[ -x /usr/local/bin/brew ]]; then
    brew_bin="/usr/local/bin/brew"
  fi

  if [[ -n "${brew_bin}" ]]; then
    eval "$("${brew_bin}" shellenv)"
  fi
}

ensure_just() {
  if command -v just >/dev/null 2>&1; then
    return
  fi

  log "just absent, installation via Homebrew..."
  brew install just
}

main() {
  ensure_homebrew
  eval_homebrew_shellenv
  ensure_just

  log "Installation des packages Homebrew depuis ${BREWFILE_PATH}"
  just --justfile "${DOTFILES_ROOT}/justfile" brew-install-packages
}

main "$@"
