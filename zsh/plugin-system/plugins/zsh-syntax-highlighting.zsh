_zsh_plugin_syntax_highlighting_path() {
  emulate -L zsh
  local hm_share="$HOME/.local/state/nix/profiles/home-manager/home-path/share"
  local brew_prefix=""

  if [[ -f "$hm_share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]]; then
    print -r -- "$hm_share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
    return 0
  fi

  if command -v brew >/dev/null 2>&1; then
    brew_prefix="$(brew --prefix 2>/dev/null)"
    if [[ -f "$brew_prefix/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]]; then
      print -r -- "$brew_prefix/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
      return 0
    fi
  fi

  return 1
}

_zsh_plugin_doctor_syntax_highlighting() {
  _zsh_plugin_syntax_highlighting_path >/dev/null || {
    print -r -- "zsh-syntax-highlighting source not found in Home Manager or Homebrew"
    return 1
  }
}

_zsh_plugin_load_syntax_highlighting() {
  local source_file
  source_file="$(_zsh_plugin_syntax_highlighting_path)" || return 1
  source "$source_file"

  if [[ -z "${ZSH_HIGHLIGHT_VERSION:-}" ]]; then
    print -ru2 -- "warning: zsh-syntax-highlighting not loaded"
    return 1
  fi
}

zsh_plugin_register \
  zsh-syntax-highlighting \
  widgets \
  99 \
  highlighting \
  _zsh_plugin_load_syntax_highlighting \
  _zsh_plugin_doctor_syntax_highlighting
