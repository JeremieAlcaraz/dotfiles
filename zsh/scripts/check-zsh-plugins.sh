#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
REAL_HOME="$HOME"
SANDBOX_DIR="$(mktemp -d "${TMPDIR:-/tmp}/zsh-plugins-check.XXXXXX")"
SANDBOX_HOME="${SANDBOX_DIR}/home"
SANDBOX_XDG="${SANDBOX_HOME}/.config"
SANDBOX_ZDOTDIR="${SANDBOX_XDG}/zsh"
PASS_COUNT=0
FAIL_COUNT=0
INITIAL_DEJA_PIDS="$(pgrep -f "$REAL_HOME/.local/bin/deja daemon" 2>/dev/null || true)"

cleanup() {
  local pid
  local current_deja_pids
  current_deja_pids="$(pgrep -f "$REAL_HOME/.local/bin/deja daemon" 2>/dev/null || true)"
  for pid in $current_deja_pids; do
    if ! grep -qx "$pid" <<< "$INITIAL_DEJA_PIDS"; then
      kill "$pid" 2>/dev/null || true
    fi
  done
  rm -rf "$SANDBOX_DIR"
}
trap cleanup EXIT

mkdir -p "$SANDBOX_ZDOTDIR"
cp "$REPO_ROOT/zsh/.zshrc" "$SANDBOX_ZDOTDIR/.zshrc"
cat > "$SANDBOX_ZDOTDIR/.zshenv" <<EOF
export XDG_CONFIG_HOME="$SANDBOX_XDG"
export XDG_STATE_HOME="$SANDBOX_HOME/.local/state"
export ZDOTDIR="$SANDBOX_ZDOTDIR"
export PATH="$REAL_HOME/.local/bin:$PATH"
export EDITOR="nvim"
export VISUAL="nvim"
export CARAPACE_BRIDGES='zsh,fish,bash,inshellisense'
EOF

ln -s "$REPO_ROOT/zsh/modules" "$SANDBOX_ZDOTDIR/modules"
ln -s "$REPO_ROOT/zsh/plugin-system" "$SANDBOX_ZDOTDIR/plugin-system"
ln -s "$REPO_ROOT/zsh/functions" "$SANDBOX_ZDOTDIR/functions"
ln -s "$REPO_ROOT/zsh/plugins" "$SANDBOX_ZDOTDIR/plugins"
ln -s "$REPO_ROOT/zsh/scripts" "$SANDBOX_ZDOTDIR/scripts"
ln -s "$REPO_ROOT/television" "$SANDBOX_XDG/television"

run_shell() {
  local profile="$1"
  local command="$2"
  HOME="$SANDBOX_HOME" \
    XDG_CONFIG_HOME="$SANDBOX_XDG" \
    XDG_STATE_HOME="$SANDBOX_HOME/.local/state" \
    ZDOTDIR="$SANDBOX_ZDOTDIR" \
    ZSH_PLUGIN_PROFILE="$profile" \
    zsh -i -c "$command"
}

check() {
  local label="$1"
  shift
  local output=""
  if output="$($@ 2>&1)"; then
    printf '[PASS] %s\n' "$label"
    PASS_COUNT=$((PASS_COUNT + 1))
  else
    printf '[FAIL] %s\n' "$label"
    [[ -n "$output" ]] && printf '  -> %s\n' "$output"
    FAIL_COUNT=$((FAIL_COUNT + 1))
  fi
}

check_syntax() {
  local file
  for file in \
    "$REPO_ROOT"/zsh/plugin-system/*.zsh \
    "$REPO_ROOT"/zsh/plugin-system/plugins/*.zsh \
    "$REPO_ROOT"/zsh/plugin-system/profiles/*.zsh; do
    zsh -n "$file"
  done
}

check_stable() {
  run_shell stable '
    [[ "$ZSH_PLUGIN_CURRENT_PROFILE" == stable ]] &&
    (( $+functions[_zsh_autosuggest_start] )) &&
    (( ! $+functions[_deja_bind_widgets] )) &&
    [[ -n "${ZSH_HIGHLIGHT_VERSION:-}" ]] &&
    bindkey -M emacs "^I" | grep -q smart-tab-for-nvim-fzf &&
    zsh-plugins doctor stable >/dev/null
  '
}

check_deja() {
  run_shell deja-lab '
    [[ "$ZSH_PLUGIN_CURRENT_PROFILE" == deja-lab ]] &&
    (( $+functions[_deja_bind_widgets] )) &&
    (( ! $+functions[_zsh_autosuggest_start] )) &&
    [[ -n "${ZSH_HIGHLIGHT_VERSION:-}" ]] &&
    bindkey -M emacs "^I" | grep -q smart-tab-for-nvim-fzf &&
    bindkey -M emacs "^]" | grep -q deja-cycle &&
    zsh-plugins doctor deja-lab >/dev/null
  '
}

check_minimal() {
  run_shell minimal '
    [[ "$ZSH_PLUGIN_CURRENT_PROFILE" == minimal ]] &&
    (( ! $+functions[_deja_bind_widgets] )) &&
    (( ! $+functions[_zsh_autosuggest_start] )) &&
    [[ -n "${ZSH_HIGHLIGHT_VERSION:-}" ]] &&
    bindkey -M emacs "^I" | grep -q smart-tab-for-nvim-fzf
  '
}

check_missing_deja() {
  run_shell stable '
    DEJA_COMMAND=/definitely/missing/deja zsh-plugins doctor deja-lab >/dev/null 2>&1 && return 1
    return 0
  '
}

check_persisted_profile() {
  run_shell stable 'ZSH_PLUGINS_NO_RESTART=1 zsh-plugins profile minimal >/dev/null' &&
  HOME="$SANDBOX_HOME" \
    XDG_CONFIG_HOME="$SANDBOX_XDG" \
    XDG_STATE_HOME="$SANDBOX_HOME/.local/state" \
    ZDOTDIR="$SANDBOX_ZDOTDIR" \
    zsh -i -c '[[ "$ZSH_PLUGIN_CURRENT_PROFILE" == minimal && "$ZSH_PLUGIN_PROFILE_SOURCE" == state ]]'
}

check "Static Zsh syntax" check_syntax
check "Stable profile preserves current plugins" check_stable
check "Deja profile is exclusive and preserves smart Tab" check_deja
check "Minimal profile disables inline suggestions" check_minimal
check "Doctor reports a missing Deja binary" check_missing_deja
check "Persisted profile survives a new shell" check_persisted_profile

printf '\nPlugin profile summary: PASS=%s, FAIL=%s\n' "$PASS_COUNT" "$FAIL_COUNT"
(( FAIL_COUNT == 0 ))
