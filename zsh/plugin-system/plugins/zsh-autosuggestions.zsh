_zsh_plugin_autosuggestions_path() {
  emulate -L zsh
  local hm_share="$HOME/.local/state/nix/profiles/home-manager/home-path/share"
  local brew_prefix=""

  if [[ -f "$hm_share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]]; then
    print -r -- "$hm_share/zsh-autosuggestions/zsh-autosuggestions.zsh"
    return 0
  fi

  if command -v brew >/dev/null 2>&1; then
    brew_prefix="$(brew --prefix 2>/dev/null)"
    if [[ -f "$brew_prefix/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]]; then
      print -r -- "$brew_prefix/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
      return 0
    fi
  fi

  return 1
}

_zsh_plugin_doctor_autosuggestions() {
  _zsh_plugin_autosuggestions_path >/dev/null || {
    print -r -- "zsh-autosuggestions source not found in Home Manager or Homebrew"
    return 1
  }
}

_zsh_plugin_load_autosuggestions() {
  local source_file
  source_file="$(_zsh_plugin_autosuggestions_path)" || return 1
  source "$source_file"
}

zsh_plugin_register \
  zsh-autosuggestions \
  widgets \
  80 \
  suggestions \
  _zsh_plugin_load_autosuggestions \
  _zsh_plugin_doctor_autosuggestions
