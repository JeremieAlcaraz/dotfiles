# ~/.zshrc (canonical)
# ACTIVE FILE: ~/.zshrc -> ~/dotfiles/zsh/.zshrc

# Configuration ZSH spécifique pour le Mac, tous les outils sont gérés via Home Manager

# Pour debug : ZSH_DEBUGRC=1 zsh
if [[ -n "$ZSH_DEBUGRC" ]]; then
  zmodload zsh/zprof
fi

# === CHARGEMENT DES MODULES ===
ZSH_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/zsh"

# Registre et profils de plugins. Les modules chargent ensuite les plugins par
# phase afin de respecter les contraintes de compinit et de ZLE.
if [[ -r "$ZSH_CONFIG_DIR/plugin-system/init.zsh" ]]; then
  source "$ZSH_CONFIG_DIR/plugin-system/init.zsh"
fi

# 1. Modules principaux (dans l'ordre)
for module in "$ZSH_CONFIG_DIR/modules"/*.zsh; do
    [[ -r "$module" ]] && source "$module"
done

# 2. Fonctions utilitaires
for func in "$ZSH_CONFIG_DIR/functions"/*.zsh; do
    [[ -r "$func" ]] && source "$func"
done

# === CONFIGURATION SSH STRICTE ===
# Interdit à Zsh de lire /etc/hosts
zstyle ':completion:*:hosts' etc-hosts-files /dev/null
zstyle ':completion:*:ssh:*' tag-order 'hosts:-host:host hosts:-domain:domain hosts:-ip:ip'
zstyle ':completion:*:*:*' ignored-patterns 'broadcasthost' 'localhost' '127.0.0.1' 'gdmf.apple.com' 'mesu.apple.com'
zstyle ':completion:*:*:*:users' ignored-patterns '_*' 'root' 'daemon' 'nobody' 'polkitd' 'jeremiealcaraz'

# === LAZYGIT AVEC CD AUTOMATIQUE ===
lg() {
  local temp_file=$(mktemp)
  lazygit -o "$temp_file" "$@"
  local worktree_path=$(cat "$temp_file")
  rm "$temp_file"
  if [ -n "$worktree_path" ]; then
    cd "$worktree_path" || exit
  fi
}

# === TRY INITIALIZATION (lazy) ===
# Charge try seulement au premier appel de la commande.
if command -v try &> /dev/null; then
  try() {
    local try_top="${TRY_TOP:-$HOME/src/tries}"
    unfunction try
    eval "$(command try init "$try_top")"

    if typeset -f try >/dev/null 2>&1; then
      try "$@"
    else
      command try "$@"
    fi
  }
fi

# === PROD INITIALIZATION (lazy) ===
# Charge prod seulement au premier appel de la commande.
if [[ -x "$HOME/.local/bin/prod.rb" ]]; then
  prod() {
    local prod_top="${PROD_PATH:-$HOME/c}"
    unfunction prod
    eval "$("$HOME/.local/bin/prod.rb" init "$prod_top")"

    if typeset -f prod >/dev/null 2>&1; then
      prod "$@"
    else
      "$HOME/.local/bin/prod.rb" "$@"
    fi
  }
fi

# Debug: afficher le temps de chargement
if [[ -n "$ZSH_DEBUGRC" ]]; then
  zprof
fi

# opencode
export PATH=~/.opencode/bin:$PATH

# bun completions
[ -s "~/.local/share/bun/_bun" ] && source "~/.local/share/bun/_bun"


# === KEYBINDINGS OVERRIDES (load last) ===
# Force Ctrl+G for navi widget (can be overridden by plugins loaded after)
if typeset -f _navi_widget >/dev/null 2>&1; then
  bindkey -M emacs '^g' _navi_widget
  bindkey -M viins '^g' _navi_widget
fi

# Force lazygit shortcut (some plugins set g=git)
alias g="lazygit"

# Lancer rapidement Claude avec la config MiniMax officielle
alias cm='claude-minimax'

# Pi / OMP: shared hub + isolated runtime
pi() {
  PI_CODING_AGENT_DIR=~/code/agents/harness/pi \
  command pi "$@"
}

# pic = Pi from local source checkout
# - prefers PIC_REPO_ROOT if set
# - otherwise auto-detects common locations
_pic_repo_root() {
  if [[ -n "${PIC_REPO_ROOT:-}" ]]; then
    echo "$PIC_REPO_ROOT"
    return 0
  fi

  local candidates=(
    "$HOME/code/pi-mono"
    "$HOME/Downloads/pi-mono"
    "$HOME/code/pi-mono"
  )

  local candidate
  for candidate in "${candidates[@]}"; do
    if [[ -x "$candidate/pi-test.sh" ]]; then
      echo "$candidate"
      return 0
    fi
  done

  return 1
}

pic() {
  local repo_root
  repo_root="$(_pic_repo_root)" || {
    echo "pic: could not resolve pi-mono repo root." >&2
    echo "Set PIC_REPO_ROOT=/absolute/path/to/pi-mono" >&2
    return 1
  }

  if [[ ! -x "$repo_root/pi-test.sh" ]]; then
    echo "pic: missing launcher: $repo_root/pi-test.sh" >&2
    return 1
  fi

  PI_CODING_AGENT_DIR=~/code/agents/harness/pi \
  "$repo_root/pi-test.sh" "$@"
}

omp() {
  PI_CONFIG_DIR=~/code/agents/harness/omp \
  PI_CODING_AGENT_DIR=~/code/agents/harness/omp \
  command omp "$@"
}


hermes() {
  HERMES_HOME=~/code/agents/harness/hermes \
  command hermes "$@"
}

export JWT_SECRET="${JWT_SECRET}"

# Added by codebase-memory-mcp install
export PATH="~/.local/bin:$PATH"

# workspace-launcher: make `wl` change cwd instead of just printing path
if command -v workspace-launcher >/dev/null 2>&1; then
  source <(workspace-launcher --zsh)
  wl() {
    workspace-launcher-cd "$@"
  }
fi

# pnpm
export PNPM_HOME="~/.local/share/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac
# pnpm end

# >>> open-knowledge cli >>>
# ! Contents within this block are managed by OpenKnowledge. Do not edit.
# ! Delete this whole block to opt out — OpenKnowledge will not re-add it.
[ -f "$HOME/.ok/env.sh" ] && . "$HOME/.ok/env.sh"
# <<< open-knowledge cli <<<

# Optional integrations above may be absent (notably in sandbox checks). Keep a
# successfully parsed interactive configuration from leaking their status.
true


export PATH="$HOME/bin:$PATH"

# Bitterbot Completion
source "~/.bitterbot/completions/bitterbot.zsh"
