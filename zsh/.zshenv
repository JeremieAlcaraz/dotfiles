# ~/.zshenv (canonical)
# ACTIVE FILE: ~/.zshenv -> ~/dotfiles/zsh/.zshenv

# Variables d'environnement chargées pour TOUTES les sessions (interactives ou non)

# === HOME MANAGER SESSION VARIABLES ===
# Source Home Manager session variables (includes CLAUDE_CONFIG_DIR, CODEX_HOME, etc.)
if [[ -f "$HOME/.local/state/nix/profiles/home-manager/home-path/etc/profile.d/hm-session-vars.sh" ]]; then
  source "$HOME/.local/state/nix/profiles/home-manager/home-path/etc/profile.d/hm-session-vars.sh"
fi

# === LOCALE GUARD ===
# Raycast (et d'autres apps macOS) exportent LC_ALL=en-FR-u-ca-… (identifiant
# de langue macOS, pas une locale POSIX) : bash/nix affichent « setlocale:
# cannot change locale » et TUIOS bascule en glyphes ASCII. On retire toute
# variable de locale non UTF-8 et on garantit une locale UTF-8 valide.
for __loc_var in LC_ALL LC_CTYPE LANG; do
  if [[ -n "${(P)__loc_var}" && "${(P)__loc_var}" != *.(UTF-8|utf-8|UTF8|utf8) ]]; then
    unset "$__loc_var"
  fi
done
unset __loc_var
[[ -z "$LANG" ]] && export LANG="en_US.UTF-8"

# === PI ===
# Pi lit ~/.pi/agent par défaut. Les terminaux ouverts avant la migration
# transmettent encore l'ancien chemin : on le retire.
[[ "$PI_CODING_AGENT_DIR" == */c/agents/harness/pi ]] && unset PI_CODING_AGENT_DIR

# === NIX USER PROFILE ===
# Home Manager installs packages (e.g. try) into ~/.nix-profile/bin.
# On this macOS/nix-darwin setup /etc/zprofile does not source nix-daemon.sh,
# so load it here before re-applying our mutable toolchain priorities below.
if [[ -f "/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh" ]]; then
  source "/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh"
fi

# === PATH PRIORITY ===
# Keep mutable user-managed toolchains ahead of Nix profile bins.
[[ -d "/opt/homebrew/bin" ]] && export PATH="/opt/homebrew/bin:$PATH"
[[ -d "/opt/homebrew/sbin" ]] && export PATH="/opt/homebrew/sbin:$PATH"
[[ -d "/usr/local/bin" ]] && export PATH="/usr/local/bin:$PATH"

# === XDG Base Directory ===
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"

# === TERM fallback ===
# Si la terminfo du TERM courant n'existe pas sur la machine (cas fréquent en SSH),
# rétrograde vers xterm-256color pour garder les TUIs fonctionnels.
if [[ -n "$TERM" && "$TERM" != "dumb" ]] && ! infocmp -x "$TERM" >/dev/null 2>&1; then
  export TERM="xterm-256color"
fi

# === npm globals (hors Nix store) ===
# Fallback robuste: utile si hm-session-vars n'est pas re-sourcé après un exec zsh.
export NPM_CONFIG_PREFIX="${NPM_CONFIG_PREFIX:-$XDG_DATA_HOME/npm}"
if [[ ":$PATH:" != *":$NPM_CONFIG_PREFIX/bin:"* ]]; then
  export PATH="$NPM_CONFIG_PREFIX/bin:$PATH"
fi

# === Cargo binaries (cargo install) ===
# Règle Cargo : binaire installé dans $CARGO_HOME/bin, défaut ~/.cargo/bin.
export CARGO_HOME="${CARGO_HOME:-$HOME/.cargo}"
if [[ ":$PATH:" != *":$CARGO_HOME/bin:"* ]]; then
  export PATH="$CARGO_HOME/bin:$PATH"
fi

# === Go binaries (go install) ===
# Règle Go : tout sous $XDG_DATA_HOME/go. Valeurs fixes, sans reprendre un ancien ~/go hérité (tmux, tuios).
export GOPATH="$XDG_DATA_HOME/go"
export GOBIN="$GOPATH/bin"
if [[ ":$PATH:" != *":$GOBIN:"* ]]; then
  export PATH="$GOBIN:$PATH"
fi

# === Éditeurs ===
export EDITOR="nvim"
export VISUAL="nvim"
export MANPAGER="nvim +Man\!"

# === Palette de couleurs (pour SketchyBar, etc.) ===
export BLACK=0xff181819
export WHITE=0xffe2e2e3
export RED=0xfffc5d7c
export GREEN=0xff9ed072
export BLUE=0xff76cce0
export YELLOW=0xffe7c664
export ORANGE=0xfff39660
export MAGENTA=0xffb39df3
export GREY=0xff7f8490
export TRANSPARENT=0x00000000
export BG0=0xff2c2e34
export BG1=0xff363944
export BG2=0xff414550

# === SOPS - Age Key ===
if [[ -z "$SOPS_AGE_KEY_FILE" ]]; then
  if [[ -f "$XDG_CONFIG_HOME/sops/age/nixos-shared-key.txt" ]]; then
    export SOPS_AGE_KEY_FILE="$XDG_CONFIG_HOME/sops/age/nixos-shared-key.txt"
  elif [[ -f "$XDG_CONFIG_HOME/sops/age/keys.txt" ]]; then
    export SOPS_AGE_KEY_FILE="$XDG_CONFIG_HOME/sops/age/keys.txt"
  fi
fi

# === Carapace - Shell completion bridges ===
export CARAPACE_BRIDGES='zsh,fish,bash,inshellisense'

# === DOTFILES ENV (repo-root overrides) ===
export DOTFILES_ROOT="${DOTFILES_ROOT:-$HOME/dotfiles}"
if [[ -f "$DOTFILES_ROOT/.dotfiles.env" ]]; then
  source "$DOTFILES_ROOT/.dotfiles.env"
fi
if [[ -f "$DOTFILES_ROOT/.dotfiles.env.local" ]]; then
  source "$DOTFILES_ROOT/.dotfiles.env.local"
fi


# === Notion API Key ===
export NOTION_API_TOKEN="${NOTION_API_TOKEN}"

# === Workspace launcher ===
export WORKSPACE_LAUNCHER_ROOT="$HOME/c:$HOME/tries:$HOME/.config"
export WORKSPACE_LAUNCHER_RECENCY=git
export WORKSPACE_LAUNCHER_GIT_DIRTY=1

# === OMP environment variables ===
[[ -f "$HOME/.omp/.env" ]] && source "$HOME/.omp/.env"
[[ -f "$HOME/.cargo/env" ]] && source "$HOME/.cargo/env"
