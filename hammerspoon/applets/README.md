# Open in Nvim WezTerm applet

Source AppleScript (versionnable) pour faire le pont Finder -> Hammerspoon URL handler.

## Build / install

```bash
just open-in-nvim-app-install
```

Par défaut, cela génère:

- `/Applications/Open in Nvim WezTerm.app`

## Uninstall

```bash
just open-in-nvim-app-uninstall
```

## Associer par défaut une extension dans Finder

1. Finder -> clic droit sur un `.md` -> `Lire les informations`
2. `Ouvrir avec` -> `Open in Nvim WezTerm.app`
3. `Tout modifier...`

Répéter pour `.js`, `.json`, etc.

## Notes

- L'app ne contient pas la logique d'édition: elle envoie uniquement `hammerspoon://finder_wezterm_nvim_open?...`.
- La logique principale reste dans `hammerspoon/Spoons/FinderWeztermNvim.spoon/`.
