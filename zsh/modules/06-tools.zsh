########################################################
#                    TOOLS MODULE                      #
# Configuration des outils externes                   #
########################################################


# =========================================================
# SSH Agent - Forcer 1Password
# =========================================================

# Utiliser l'agent 1Password si disponible
if [ -S "$HOME/.1password/agent.sock" ]; then
  export SSH_AUTH_SOCK="$HOME/.1password/agent.sock"
fi





# === PATH CONFIGURATION ===
# Add local user binaries to PATH
if [[ -d "$HOME/.local/bin" ]]; then
    export PATH="$HOME/.local/bin:$PATH"
fi

# === ANY-NIX-SHELL - auto load nix-shell/flake envs ===
if command -v any-nix-shell &> /dev/null; then
    any-nix-shell zsh --info-right | source /dev/stdin
fi
# === ZOXIDE - Navigation intelligente ===
if command -v zoxide &> /dev/null; then
    eval "$(zoxide init zsh --no-cmd)"
    alias z='__zoxide_z'
    alias za='__zoxide_za'
    alias zq='__zoxide_zq'

    # zi : paths abrégés (~) + preview du contenu du dossier
    zi() {
      local result
      result=$(zoxide query --list --score 2>/dev/null \
        | sed "s|$HOME|~|g" \
        | fzf \
            --height=50% \
            --layout=reverse \
            --border=rounded \
            --prompt='z> ' \
            --preview='ls -1 "${$(echo {2..}):s/~/$HOME/}" 2>/dev/null | head -20' \
            --preview-window=right:35%:wrap \
            --with-nth=2.. \
        | awk '{print $NF}')
      [[ -n "$result" ]] && cd "${result/\~/$HOME}"
    }
fi

# === ATUIN - Shell history sync ===
if command -v atuin &> /dev/null; then
    eval "$(atuin init zsh)"
fi

# === NAVI - Configuration et alias ===
if command -v navi &> /dev/null; then
    export NAVI_PATH="$HOME/.config/navi/cheats"
    alias navi='navi --path "$NAVI_PATH"'
fi

# === NNN - Configuration ===
if command -v nnn &> /dev/null; then
    export NNN_TMPFILE="$HOME/.config/nnn/.lastd"
    export NNN_OPTS="AdHoU"
    export NNN_FCOLORS='c1e2272e006033f7c6d6abc4'
fi

# === BAT - Configuration ===
if command -v bat &> /dev/null; then
    export BAT_THEME=tokyonight_night
fi


# === SCRIPTS PERSONNELS - Utilitaires GitHub ===
if [[ -d "$HOME/.config/zsh/scripts" ]]; then
    export PATH="$HOME/.config/zsh/scripts:$PATH"

# Dotfiles scripts (dev tools)
if [[ -d "$HOME/dotfiles/scripts" ]]; then
    export PATH="$HOME/dotfiles/scripts:$PATH"
    
    # Alias pour le téléchargeur de dossiers GitHub
    if [[ -f "$HOME/.config/zsh/scripts/github-folder-downloader.sh" ]]; then
        alias gh-dl="github-folder-downloader.sh"
    fi
    # Alias pour la suppression de dépôts GitHub (picker fzf)
    if [[ -f "$HOME/.config/zsh/scripts/delete-repo.sh" ]]; then
        alias dgh="delete-repo.sh"
    fi 
    # Alias pour créer un dépôt GitHub
    if [[ -f "$HOME/.config/zsh/scripts/mkrepo.sh" ]]; then
        alias cgh="mkrepo.sh"
    fi
fi

# Dotfiles scripts alias
if [[ -f "$HOME/dotfiles/scripts/pick-local-skill.sh" ]]; then
    alias pick-local-skill="$HOME/dotfiles/scripts/pick-local-skill.sh"
fi


# == DOTFILE MANAGER FOR STOW ==
if [[ -f "$HOME/dotfiles/scripts/shell/dotfiles-manager.sh" ]]; then
    source "$HOME/dotfiles/scripts/shell/dotfiles-manager.sh"
fi


# vivid: LS_COLORS global theme
if command -v vivid &>/dev/null; then
  export LS_COLORS="$(vivid generate tokyonight-night)"
fi
# === DEBUG TOOLS (lazy load) ===
function zhooks() {
    source "${ZDOTDIR:-$HOME}/.zsh/plugins/zhooks/zhooks.plugin.zsh"
    unfunction zhooks
    zhooks "$@"
}
