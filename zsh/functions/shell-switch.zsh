# Shell switching shortcuts
# Unset shell version variables to prevent Starship from showing multiple shells

# Switch to Nushell
n() {
    unset ZSH_VERSION FISH_VERSION NU_VERSION STARSHIP_SHELL
    exec nu
}


# Switch to Fish
f() {
    unset ZSH_VERSION FISH_VERSION NU_VERSION STARSHIP_SHELL
    exec fish
}
