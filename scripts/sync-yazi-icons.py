#!/usr/bin/env python3
"""Copie icons/icons.toml dans le bloc [icon] généré de yazi/theme.toml.

yazi ne sait pas inclure un autre fichier : le bloc entre les marqueurs est
réécrit à chaque appel. superfile lit icons/icons.toml directement.
Usage : scripts/sync-yazi-icons.py [--check]
"""

import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "icons" / "icons.toml"
THEME = ROOT / "yazi" / "theme.toml"
BEGIN = "# ===== Icons generated from icons/icons.toml (just icons-sync) ====="
END = "# ===== End generated icons ====="
KAKU = "# ===== Kaku Yazi Flavor (managed) ====="


def build_theme(theme: str, source: str) -> str:
    tomllib.loads(source)  # refuse une source invalide
    body = source[source.index("\n[icon]\n") + 1:].rstrip("\n")
    block = f"{BEGIN}\n{body}\n{END}\n"
    if BEGIN in theme:
        start = theme.index(BEGIN)
        end = theme.index(END, start) + len(END) + 1
    else:
        # Première migration : remplace le [icon] écrit à la main, avant le bloc Kaku.
        start = theme.index("\n[icon]\n") + 1
        end = theme.index(KAKU)
        block += "\n"
    result = theme[:start] + block + theme[end:]
    tomllib.loads(result)
    return result


def main() -> int:
    theme = THEME.read_text(encoding="utf-8")
    result = build_theme(theme, SOURCE.read_text(encoding="utf-8"))
    if "--check" in sys.argv[1:]:
        if result != theme:
            print("yazi/theme.toml n'est pas à jour : lancer `just icons-sync`")
            return 1
        return 0
    if result != theme:
        THEME.write_text(result, encoding="utf-8")
        print("yazi/theme.toml mis à jour")
    return 0


if __name__ == "__main__":
    sys.exit(main())
