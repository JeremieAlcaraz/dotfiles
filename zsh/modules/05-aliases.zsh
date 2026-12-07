# === NAVIGATION ET SYSTÈME ===
alias ..="cd .."
alias ...="cd ../.."
alias ....="cd ../../.."
alias home="cd ~"
alias x="exit"
alias c="clear"

# Listing (eza si disponible, sinon ls par défaut)
if command -v eza &> /dev/null; then
    alias ls="eza --icons=always --ignore-glob='.DS_Store|Android|Movies|Music|Pictures|node_modules|__pycache__|.pyc|venv|.venv|.git|.svn|.hg'"
    alias ll="eza -la --icons --group-directories-first --ignore-glob='.DS_Store|Android|Movies|Music|Pictures|node_modules|__pycache__|.pyc|venv|.venv|.git|.svn|.hg'"
    alias ll_="eza -la --icons --group-directories-first --ignore-glob='.DS_Store|Android|Movies|Music|Pictures|node_modules|__pycache__|.pyc|venv|.venv|.git|.svn|.hg|_*'"
    alias ll_.="eza -la --icons --group-directories-first --ignore-glob='.*|Android|Movies|Music|Pictures|node_modules|__pycache__|.pyc|venv|.venv|_*'"
    alias lt="eza --tree --level=2 --long --icons --git --ignore-glob='.DS_Store|Android|Movies|Music|Pictures|node_modules|__pycache__|.pyc|venv|.venv|.git|.svn|.hg'"
    alias ltd="eza --tree --level=2 --long --icons --git -a --git-ignore --ignore-glob='.DS_Store|Android|Movies|Music|Pictures|node_modules|__pycache__|.pyc|venv|.venv|.git|.svn|.hg'"
    alias tree="eza --tree --icons --git --ignore-glob='.DS_Store|Android|Movies|Music|Pictures|node_modules|__pycache__|.pyc|venv|.venv|.git|.svn|.hg'"
    alias lla="eza -la --icons --group-directories-first"
    alias la="eza -la --icons --group-directories-first --ignore-glob='.DS_Store|Android|Movies|Music|Pictures|node_modules|__pycache__|.pyc|venv|.venv|.git|.svn|.hg'"
else
    alias ll="ls -la"
    alias ll_="ls -la"
    alias ll_.="ls -l"
fi

# === CONFIGURATION SHELL ===

alias reload-zsh="source ~/.zshrc"
alias edit-zsh="nvim ~/.zshrc"
alias edit-zshenv="nvim ~/.zshenv"

# === SYSTÈME macOS ===
# Analyse disque interactive sans traverser les volumes montés / autres filesystems.
alias clean="dua i -x ~"
alias clean-dsstore="find ~ -name .DS_Store -delete"
alias show-hidden="defaults write com.apple.finder AppleShowAllFiles YES && killall Finder"
alias hide-hidden="defaults write com.apple.finder AppleShowAllFiles NO && killall Finder"
alias theme="macos-appearance"
alias ttheme="macos-appearance toggle"
alias unq="~/dotfiles/scripts/unquarantine.sh"  # Supprimer la quarantaine d'une app

# === RÉSEAU ===
alias ssh="TERM=xterm-256color ssh"
alias ping="ping -c 5"
alias ports="lsof -i -P -n | grep LISTEN"

# === RACCOURCIS PRATIQUES ===
alias h="history"
alias j="jobs"
# alias path="echo $PATH | tr ':' '\n'"
alias reload="exec zsh"
alias v="nvim"
# Ouvre Neovim en forçant la racine projet sur le dossier courant (utile en monorepo)
alias vc='nvim -c "lua vim.g.root_spec = {\"cwd\"}; require(\"lazyvim.util\").root.cache = {}" -c "cd ."'
# Comme vc, puis ouvre directement Snacks Explorer en mode cwd (<leader>E)
alias ve='nvim -c "lua vim.g.root_spec = {\"cwd\"}; require(\"lazyvim.util\").root.cache = {}" -c "cd ." -c "lua Snacks.explorer()"'
alias m="ncspot"
# Yazi function - change directory after quit
function y() {
    local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
    local raycast_state_file="$HOME/.config/yazi/raycast-file-actions.json"
    rm -f -- "$raycast_state_file"
    command yazi "$@" --cwd-file="$tmp"
    IFS= read -r -d '' cwd < "$tmp"
    [ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"
    rm -f -- "$raycast_state_file"
    rm -f -- "$tmp"
}

# superfile (spf) - change de dossier après une sortie avec Q (cd_on_quit)
function s() {
    command spf "$@"
    local lastdir_file="${XDG_STATE_HOME:-$HOME/.local/state}/superfile/lastdir"
    [ -f "$lastdir_file" ] || return 0
    # Le fichier contient « cd '<chemin>' » non échappé : on lit le chemin sans l'exécuter.
    local dir="$(<"$lastdir_file")"
    rm -f -- "$lastdir_file"
    dir="${dir#cd \'}"; dir="${dir%\'}"
    [ "$dir" != "$PWD" ] && [ -d "$dir" ] && builtin cd -- "$dir"
    return 0
}


# === TOOLS ===
alias zb="zerobrew" # Zerobrew - Homebrew package manager
# ripid -> rip (process killer TUI from cesarferreira/tap), sans écraser rip2 (safe-rm)
if [[ -x "/opt/homebrew/opt/rip/bin/rip" ]]; then
    alias ripid="/opt/homebrew/opt/rip/bin/rip"
fi

# Ironclaw patché (override privé Tailscale)
# Utilise le binaire compilé localement dans ~/code/ironclaw-upstream.
ironclaw-patched() {
    local patched_bin="$HOME/code/ironclaw-upstream/target/release/ironclaw"
    if [[ ! -x "$patched_bin" ]]; then
        echo "ironclaw-patched: binaire introuvable: $patched_bin" >&2
        echo "Build: cd ~/code/ironclaw-upstream && cargo build --release" >&2
        return 1
    fi

    IRONCLAW_WASM_ALLOW_PRIVATE_IPS=true \
    IRONCLAW_WASM_PRIVATE_HOST_ALLOWLIST="host.tailnet.example" \
    "$patched_bin" "$@"
}
alias icp='ironclaw-patched'

alias aero-fix='pkill -f "/Applications/AeroSpace.app/Contents/MacOS/AeroSpace" 2>/dev/null; sleep 1; open -a AeroSpace; sleep 1; for ws in $(aerospace list-workspaces --all); do aerospace flatten-workspace-tree --workspace "$ws"; aerospace balance-sizes --workspace "$ws"; done; aerospace reload-config'
alias aero-split='aero-split-pick right'
alias aero-organize='/bin/bash ~/.config/aerospace/organize-workspaces.sh'




########################################################
#                      GIT ALIASES                     #
########################################################
alias gc="git clone"
alias add="git add"
alias commit="git commit"
alias pull="git pull"
alias gs="git status"
alias gdiff="git diff HEAD"
alias vdiff="git difftool HEAD"
alias log="git log --color --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit"
alias cfg="git --git-dir=$HOME/dotfiles/ --work-tree=$HOME"
alias push="git push"
alias g="lazygit"
alias d="lazydocker"

########################################################
#                      NIX ALIASES                     #
########################################################
alias nd="nix develop"
alias drs="sudo darwin-rebuild switch --flake ~/code/infra#marigold"
alias sops-edit='SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/key.txt" sops'
alias sops-view='SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/key.txt" sops --decrypt'

# Home Manager - profil unique
# Utilise un suffixe horodaté pour éviter les collisions de fichiers *.backup.
hm_switch() {
  local backup_ext
  backup_ext="backup-$(date +%Y%m%d-%H%M%S)"
  cd "$HOME/code/infra" || return 1
  home-manager switch -b "$backup_ext" --flake .#jeremiealcaraz
}
alias hm-switch='hm_switch'
alias hms='hm_switch'
