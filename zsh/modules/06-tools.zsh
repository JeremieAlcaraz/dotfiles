########################################################
#                    TOOLS MODULE                      #
# Configuration des outils (source de vérité unique)  #
########################################################

# === SSH Agent - 1Password ===
if [ -S "$HOME/.1password/agent.sock" ]; then
  export SSH_AUTH_SOCK="$HOME/.1password/agent.sock"
fi

# === LOCAL BINARIES ===
if [[ -d "$HOME/.local/bin" ]]; then
    export PATH="$HOME/.local/bin:$PATH"
fi

# === DOTFILES SCRIPTS ===
if [[ -d "$HOME/dotfiles/scripts" ]]; then
    export PATH="$HOME/dotfiles/scripts:$PATH"
    if [[ -f "$HOME/dotfiles/scripts/skills-manager.sh" ]]; then
        alias skills-list="skills-manager.sh list"
        alias skills-find="skills-manager.sh find"
        alias skills-remove="skills-manager.sh remove"
        alias skills-check="skills-manager.sh check"
        alias skills-update="skills-manager.sh update"
        alias skills-init="skills-manager.sh init"
        alias skills-pick="skills-manager.sh pick"
    fi
fi

# === MISE - Version manager (lazy init) ===
# 34% du startup time pour rien si pas utilisé. On charge à la demande.
if [[ -x "$HOME/.local/bin/mise" ]]; then
    mise() {
        unfunction mise
        eval "$($HOME/.local/bin/mise activate zsh)"
        command mise "$@"
    }
fi

# === FNM - Node manager (lazy init) ===
# Flow recommandé:
# - node/npm globaux (Nix) par défaut pour shell/scripts/agents.
# - fnm chargé seulement quand tu en as besoin pour switcher de version.
if command -v fnm &> /dev/null; then
    __fnm_lazy_init() {
        if [[ -n "${__FNM_LAZY_READY:-}" ]]; then
            return 0
        fi
        export __FNM_LAZY_READY=1

        # En shell nix develop, garder la toolchain Node fournie par Nix.
        local nix_node_path
        nix_node_path="$(whence -p node 2>/dev/null || true)"
        if [[ -n "${IN_NIX_SHELL:-}" && -n "$nix_node_path" ]]; then
            return 0
        fi

        eval "$(command fnm env --shell zsh)" >/dev/null 2>&1 || true
    }

    # Initialise fnm à la demande sans coût au startup shell.
    fnm() {
        __fnm_lazy_init
        command fnm "$@"
    }

    # Raccourci pratique: nuse 20 / nuse 22 / nuse --install-if-missing
    nuse() {
        __fnm_lazy_init
        command fnm use "$@"
    }
fi

# === ANY-NIX-SHELL - auto load nix-shell/flake envs ===
if command -v any-nix-shell &> /dev/null; then
    any-nix-shell zsh --info-right | source /dev/stdin
fi

# === ZOXIDE - Navigation intelligente ===
if command -v zoxide &> /dev/null; then
    # Init officielle zoxide (commandes + complétions natives)
    eval "$(zoxide init zsh)"

    # Raccourcis optionnels
    alias za='__zoxide_za'
    alias zq='__zoxide_zq'

    # zi : paths abrégés (~) + preview eza colorée
    zi() {
      local result
      result=$(zoxide query --list --score 2>/dev/null \
        | sed "s|$HOME|~|g" \
        | awk 'BEGIN{OFS="\t"} {path=$2; n=split(path,a,"/"); proj=a[n]; print "\033[38;5;219m" proj "\033[0m" OFS path}' \
        | fzf \
            --height=50% \
            --layout=reverse \
            --border=rounded \
            --prompt='z> ' \
            --ansi \
            --delimiter='\t' \
            --with-nth=1 \
            --preview='p=$(echo {2} | sed "s|~|'"$HOME"'|"); eza --color=always --icons --oneline --group-directories-first "$p" 2>/dev/null' \
            --preview-window=right:67%:nowrap \
            --tiebreak=index \
        | cut -f2)
      [[ -n "$result" ]] && cd "${result/\~/$HOME}"
    }

    # zf : filtre zoxide + choix interactif
    zf() {
      local result
      result=$(zoxide query --list --score -- "$@" 2>/dev/null \
        | awk 'BEGIN{OFS="\t"} {score=$1; path=$2; n=split(path,a,"/"); proj=a[n]; print "\033[38;5;219m" proj "\033[0m" OFS path OFS score}' \
        | sed "s|$HOME|~|g" \
        | fzf \
            --height=50% \
            --layout=reverse \
            --border=rounded \
            --prompt='zf> ' \
            --ansi \
            --delimiter='\t' \
            --with-nth=1,2 \
            --preview='p=$(echo {2} | sed "s|~|'"$HOME"'|"); eza --color=always --icons --oneline --group-directories-first "$p" 2>/dev/null' \
            --preview-window=right:67%:nowrap \
            --tiebreak=index \
        | cut -f2)
      [[ -n "$result" ]] && cd "${result/\~/$HOME}"
    }
fi

# === ATUIN - Shell history sync ===
if command -v atuin &> /dev/null; then
    eval "$(atuin init zsh)"
fi

# === NAVI - Cheatsheets interactifs ===
if command -v navi &> /dev/null; then
    export NAVI_PATH="$HOME/.config/navi/cheats"
    alias navi='navi --path "$NAVI_PATH"'
fi

# === TABIEW - CSV viewer ===
if command -v tw &> /dev/null; then
    alias tabview="tw"
    alias tabiew="tw"
fi

# === BROOT - File tree explorer ===
if command -v broot &> /dev/null; then
    function br {
        local cmd cmd_file code
        cmd_file=$(mktemp)
        if broot --outcmd "$cmd_file" "$@"; then
            cmd=$(<"$cmd_file")
            command rm -f "$cmd_file"
            eval "$cmd"
        else
            code=$?
            command rm -f "$cmd_file"
            return "$code"
        fi
    }
fi

# === BAT - Cat amélioré ===
if command -v bat &> /dev/null; then
    export BAT_THEME=tokyonight_night
fi

# === VIVID - LS_COLORS thème ===
if command -v vivid &>/dev/null; then
  export LS_COLORS="$(vivid generate tokyonight-night)"
fi

# === DIRENV - Gestion d'environnements par projet ===
if command -v direnv &> /dev/null; then
    eval "$(direnv hook zsh)"
fi

# === SCRIPTS PERSONNELS ===
# Scripts dans ~/.config/zsh/scripts (gérés par Home Manager)
if [[ -d "$HOME/.config/zsh/scripts" ]]; then
    export PATH="$HOME/.config/zsh/scripts:$PATH"

    # Alias pour les scripts GitHub
    [[ -f "$HOME/.config/zsh/scripts/github-folder-downloader.sh" ]] && alias gh-dl="github-folder-downloader.sh"
    [[ -f "$HOME/.config/zsh/scripts/delete-repo.sh" ]] && alias dgh="delete-repo.sh"
    [[ -f "$HOME/.config/zsh/scripts/mkrepo.sh" ]] && alias cgh="mkrepo.sh"
fi

# === TELEVISION - Fuzzy Finder ===
# Keybindings: Ctrl+Y (smart autocomplete), Ctrl+O (shell history)
if command -v tv &> /dev/null; then
    if [[ -f "$HOME/.config/television/shell/integration.zsh" ]]; then
        source "$HOME/.config/television/shell/integration.zsh"
    fi
fi

# === CCL - CLI pour MiniMax ===
ccl() {
    command ccl "$@"
}

# === GHOSTTY - tmux auto-attach ===
# Désactivé : Ghostty démarre maintenant sur un shell normal.
# Pour attacher manuellement : tmux new-session -A -s main
# if [[ "${TERM_PROGRAM:-}" == "ghostty" && -z "${TMUX:-}" ]] && command -v tmux >/dev/null 2>&1; then
#     exec tmux new-session -A -s main
# fi

# === WEZTERM - Titres de tabs intelligents ===
# Envoie le contexte git/dossier à WezTerm via OSC 1337 SetUserVar.
# Déclenché après chaque commande (precmd hook).
# Guard : ne s'active que dans WezTerm ($WEZTERM_PANE est défini par WezTerm).
if [[ -n "${WEZTERM_PANE:-}" ]]; then
  __wezterm_set_user_var() {
    local name="$1"
    local value="$2"
    local encoded
    encoded="$(printf '%s' "$value" | base64 | tr -d '\n')"

    # In tmux, wrap OSC for passthrough to the outer terminal (WezTerm).
    if [[ -n "${TMUX:-}" ]]; then
      printf '\033Ptmux;\033\033]1337;SetUserVar=%s=%s\007\033\\' "$name" "$encoded"
      return
    fi

    printf '\033]1337;SetUserVar=%s=%s\007' "$name" "$encoded"
  }

  __wezterm_update_tab_title() {
    local title git_branch git_root repo_name
    git_branch=$(git branch --show-current 2>/dev/null)

    if [[ -n "$git_branch" ]]; then
      if [[ "$git_branch" == "main" || "$git_branch" == "master" ]]; then
        # Pour main/master : affiche nom-repo/main
        git_root=$(git rev-parse --show-toplevel 2>/dev/null)
        repo_name=$(basename "$git_root")
        title="${repo_name}/${git_branch}"
      else
        # Autres branches : affiche la branche directement (ex: feat/toto)
        title="$git_branch"
      fi
    else
      # Hors dépôt git : affiche le nom du dossier courant
      title="${PWD##*/}"
    fi

    # Envoie la variable à WezTerm via OSC 1337 (avec passthrough tmux si besoin)
    __wezterm_set_user_var "WEZTERM_TAB_TITLE" "$title"
  }

  autoload -Uz add-zsh-hook
  add-zsh-hook precmd __wezterm_update_tab_title
fi
