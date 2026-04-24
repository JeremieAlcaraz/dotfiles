# ~/.zshenv - Version corrigée
# ~/.zshenv - Version corrigée avec priorité forcée
export XDG_CONFIG_HOME="$HOME/.config"

# Éditeurs
export EDITOR="nvim"
export VISUAL="nvim"
export MANPAGER="nvim +Man\!"

# Palette de couleurs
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

# Homebrew - nécessaire partout (scripts, shells non-interactifs, etc.)
# Mettre EN PREMIER pour éviter que Nix ne prenne le dessus
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"

# TERM fallback: si l'entrée terminfo n'existe pas sur la machine courante,
# on rétrograde vers xterm-256color pour éviter les TUIs cassés (souvent en SSH).
if [[ -n "$TERM" && "$TERM" != "dumb" ]] && ! infocmp -x "$TERM" >/dev/null 2>&1; then
  export TERM="xterm-256color"
fi

# Cargo binaries (cargo install)
# Règle Cargo : binaire installé dans $CARGO_HOME/bin, défaut ~/.cargo/bin.
export CARGO_HOME="${CARGO_HOME:-$HOME/.cargo}"
if [[ ":$PATH:" != *":$CARGO_HOME/bin:"* ]]; then
  export PATH="$CARGO_HOME/bin:$PATH"
fi

# Go binaries (go install)
# Règle Go : binaire installé dans $GOBIN si défini, sinon $GOPATH/bin, sinon ~/go/bin.
export GOPATH="${GOPATH:-$HOME/go}"
export GOBIN="${GOBIN:-$GOPATH/bin}"
if [[ ":$PATH:" != *":$GOBIN:"* ]]; then
  export PATH="$GOBIN:$PATH"
fi

# Age Key
export SOPS_AGE_KEY_FILE="$XDG_CONFIG_HOME/sops/age/keys.txt"

# Workspace launcher
export WORKSPACE_LAUNCHER_ROOT="$HOME/c:$HOME/.config:$HOME"
export WORKSPACE_LAUNCHER_RECENCY=git
export WORKSPACE_LAUNCHER_GIT_DIRTY=1
