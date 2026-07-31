_zsh_plugin_deja_binary() {
  emulate -L zsh

  if [[ -n "${DEJA_COMMAND:-}" ]]; then
    [[ -x "$DEJA_COMMAND" ]] || return 1
    print -r -- "$DEJA_COMMAND"
    return 0
  fi

  if (( $+commands[deja] )); then
    print -r -- "$commands[deja]"
    return 0
  fi

  return 1
}

_zsh_plugin_doctor_deja() {
  _zsh_plugin_deja_binary >/dev/null || {
    if [[ -n "${DEJA_COMMAND:-}" ]]; then
      print -r -- "DEJA_COMMAND is not executable: $DEJA_COMMAND"
    else
      print -r -- "deja binary not found on PATH"
    fi
    return 1
  }
}

_zsh_plugin_load_deja() {
  local deja_binary
  deja_binary="$(_zsh_plugin_deja_binary)" || return 1

  # Preserve the custom smart Tab widget. Deja alternatives use Ctrl+] instead.
  (( ${+DEJA_CYCLE_KEY} )) || export DEJA_CYCLE_KEY='^]'

  eval "$("$deja_binary" init zsh)"
}

zsh_plugin_register \
  deja \
  widgets \
  80 \
  suggestions \
  _zsh_plugin_load_deja \
  _zsh_plugin_doctor_deja
