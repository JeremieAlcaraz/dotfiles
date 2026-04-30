########################################################
#                   GIT HELPERS                        #
########################################################

# Ouvre le remote git (origin par défaut) dans le navigateur
# Usage:
#   gr            -> ouvre origin
#   gr upstream   -> ouvre upstream
gr() {
    local remote="${1:-origin}"
    local url opener

    url="$(git remote get-url "$remote" 2>/dev/null)" || {
        echo "gr: remote '$remote' introuvable"
        return 1
    }

    # user@host:owner/repo(.git) -> https://host/owner/repo
    if [[ $url =~ ^[^@]+@([^:]+):(.+)$ ]]; then
        url="https://${match[1]}/${match[2]}"
    # ssh://user@host/owner/repo(.git) -> https://host/owner/repo
    elif [[ $url =~ ^ssh://[^@]+@([^/]+)/(.+)$ ]]; then
        url="https://${match[1]}/${match[2]}"
    fi

    url="${url%.git}"

    if command -v open >/dev/null 2>&1; then
        opener="open"
    elif command -v xdg-open >/dev/null 2>&1; then
        opener="xdg-open"
    else
        echo "gr: aucun opener trouvé (open/xdg-open)"
        echo "$url"
        return 1
    fi

    echo "Ouverture: $url"
    "$opener" "$url"
}
