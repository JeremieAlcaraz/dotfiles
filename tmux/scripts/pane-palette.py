#!/usr/bin/env python3
"""Émet une palette tmux locale (Catppuccin Frappe + cube/gris xterm).

Évite les 256 allers-retours OSC 4 entre Herdr, tmux et Kitty.
Les 16 couleurs ANSI suivent kitty/themes/catppuccin-frappe.conf ; adapter
ces valeurs si le thème Kitty change. Les couleurs RGB directes sont inchangées.
Usage : python3 pane-palette.py | tmux source-file -
"""

ANSI = (
    "51576d", "e78284", "a6d189", "e5c890",
    "8caaee", "f4b8e4", "81c8be", "b5bfe2",
    "626880", "e78284", "a6d189", "e5c890",
    "8caaee", "f4b8e4", "81c8be", "a5adce",
)


def palette():
    colors = list(ANSI)
    levels = (0, 95, 135, 175, 215, 255)
    for r in levels:
        for g in levels:
            for b in levels:
                colors.append(f"{r:02x}{g:02x}{b:02x}")
    for index in range(24):
        level = 8 + index * 10
        colors.append(f"{level:02x}" * 3)
    return colors


if __name__ == "__main__":
    for index, color in enumerate(palette()):
        print(f"set-option -gw pane-colours[{index}] '#{color}'")
