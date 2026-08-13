_zsh_plugin_doctor_fzf_tab() {
  [[ -f "$ZSH_CONFIG_DIR/plugins/fzf-tab/fzf-tab.zsh" ]] || {
    print -r -- "missing $ZSH_CONFIG_DIR/plugins/fzf-tab/fzf-tab.zsh"
    return 1
  }
}

_zsh_plugin_load_fzf_tab() {
  _fzf_tab_lazy_init() {
    (( ${+_FZF_TAB_LAZY_INITIALIZED} )) && return 0
    typeset -g _FZF_TAB_LAZY_INITIALIZED=1

    if [[ ! -f "$ZSH_CONFIG_DIR/plugins/fzf-tab/fzf-tab.zsh" ]]; then
      return 1
    fi

    zstyle ':completion:*:descriptions' format '[%d]'
    zstyle ':completion:*' group-name ''

    zstyle ':fzf-tab:*' prefix ''
    zstyle ':fzf-tab:*' switch-group '<' '>'
    zstyle ':fzf-tab:*' fzf-flags \
      --ansi \
      --height=80% \
      --layout=reverse \
      --border=rounded \
      --prompt='> ' \
      --marker='✓' \
      --pointer='▶' \
      --separator='─' \
      --info=inline \
      --scrollbar='┃' \
      --tabstop=16 \
      --color=bg:#1e1e2e,fg:#cdd6f4,hl:#89b4fa \
      --color=fg+:#f5e0dc,bg+:#313244,hl+:#89b4fa \
      --color=spinner:#f38ba8,header:#f9e2af,info:#94e2d5 \
      --color=pointer:#f38ba8,marker:#a6e3a1,prompt:#89b4fa \
      --color=scrollbar:#585b70,border:#585b70

    zstyle ':completion:*' fzf-search-display true
    zstyle ':fzf-tab:complete:*' fzf-bindings 'space:toggle+down'
    zstyle ':fzf-tab:*' query-string prefix first
    zstyle ':fzf-tab:complete:git-*' option-preview 'git help $word | col -bx | head -200'

    source "$ZSH_CONFIG_DIR/plugins/fzf-tab/fzf-tab.zsh"

    if (( $+widgets[fzf-tab-complete] )); then
      local keymap
      for keymap in emacs viins; do
        bindkey -M "$keymap" '^I' fzf-tab-complete
      done
    fi

    return 0
  }

  # Load immediately after compinit. A lazy wrapper can otherwise be captured
  # by fzf-tab as its original widget and recurse indefinitely.
  _fzf_tab_lazy_init >/dev/null 2>&1 || return 1

  _smart_tab_for_nvim_fzf() {
    local -a tokens
    local cmd=""
    local trigger="${FZF_COMPLETION_TRIGGER-**}"
    setopt localoptions noshwordsplit noksh_arrays noposixbuiltins
    tokens=(${(z)LBUFFER})
    cmd="${tokens[1]-}"

    if (( $+widgets[fzf-completion] )) \
      && [[ -n "$trigger" ]] \
      && [[ "$cmd" == "nvim" || "$cmd" == "v" ]] \
      && [[ "$LBUFFER" == *"$trigger" ]] \
      && [[ -z "$RBUFFER" ]]; then
      zle fzf-completion
      return
    fi

    if (( $+widgets[fzf-tab-complete] )); then
      zle fzf-tab-complete
    else
      zle complete-word
    fi
  }
  zle -N smart-tab-for-nvim-fzf _smart_tab_for_nvim_fzf

  # NOTE: declare `local keymap` once for this whole function. Re-declaring
  # `local keymap` a second time in the same scope, after a prior loop already
  # set it (e.g. to "vicmd"), makes zsh treat the bare `local` as a typeset
  # introspection call and print `keymap=<value>` to stdout - this is the
  # source of the stray "keymap=vicmd" line seen at shell startup.
  local keymap

  if (( $+widgets[carapace-force-completion] )); then
    for keymap in emacs viins vicmd; do
      bindkey -M "$keymap" '^[m' carapace-force-completion
    done
  fi

  for keymap in emacs viins; do
    bindkey -M "$keymap" '^I' smart-tab-for-nvim-fzf
  done
}

zsh_plugin_register \
  fzf-tab \
  completion \
  40 \
  completion-ui \
  _zsh_plugin_load_fzf_tab \
  _zsh_plugin_doctor_fzf_tab
