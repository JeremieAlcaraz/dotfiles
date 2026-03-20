# Syntax highlighting - DOIT ÊTRE EN DERNIER

# Home Manager installe les packages dans ce profil.
HM_SHARE="$HOME/.local/state/nix/profiles/home-manager/home-path/share"

_source_if_exists() {
    local f="$1"
    [[ -f "$f" ]] && source "$f"
}

# 1) zsh-autosuggestions
_source_if_exists "$HM_SHARE/zsh-autosuggestions/zsh-autosuggestions.zsh"
if ! typeset -f _zsh_autosuggest_start >/dev/null 2>&1 && command -v brew >/dev/null 2>&1; then
    _source_if_exists "$(brew --prefix)/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
fi

# 2) zsh-syntax-highlighting (chargement direct en dernier)
_source_if_exists "$HM_SHARE/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
if [[ -z "${ZSH_HIGHLIGHT_VERSION:-}" ]] && command -v brew >/dev/null 2>&1; then
    _source_if_exists "$(brew --prefix)/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi

# 3) Signal faible pour debug si absent.
if [[ -z "${ZSH_HIGHLIGHT_VERSION:-}" ]]; then
    echo "warning: zsh-syntax-highlighting not loaded" >&2
fi
