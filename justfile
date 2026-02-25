# Dotfiles — task runner (https://just.systems)
# `just` with no argument lists every recipe.

default:
    @just --list

# Preview / apply symlinks with Dotbot
dotbot-dry-run:
    bash install -n

dotbot-apply:
    bash install

# Homebrew packages
brew-install:
    brew bundle --file Brewfile

brew-check:
    brew bundle check --file Brewfile --no-upgrade

bootstrap-brew:
    bash scripts/bootstrap-brew.sh

# Inspect which files are symlinked where
show-link:
    nu scripts/show-link.nu --fast --max-files 80

show-symlinks depth="4":
    nu scripts/show-symlinks.nu --max-depth {{depth}}

# Shared yazi/superfile icons: regenerate yazi/theme.toml [icon] block from one source
icons-sync:
    python3 scripts/sync-yazi-icons.py

icons-check:
    python3 scripts/sync-yazi-icons.py --check

# Secrets are never committed: *.tpl files hold op:// references,
# and this recipe renders them with the 1Password CLI.
env:
    #!/usr/bin/env bash
    set -euo pipefail
    gen() { op inject --force -i "$1" -o "$2" >/dev/null && chmod 600 "$2" && echo "✅ $2"; }
    gen .dotfiles.env.local.tpl .dotfiles.env.local
    gen tmux/notify.env.tpl tmux/notify.env
