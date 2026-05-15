# Kanata switch guide (dotfiles)

This setup gives you a single entrypoint to switch keyboard runtime:

- `just switch-kbd`

It opens a gum menu with 2 options:

- `kanata — active Kanata en background (auto-relance login/crash/reboot) et stoppe Karabiner proprement`
- `karabiner — stoppe Kanata proprement et restaure Karabiner`

## One-time setup

From repo root:

```bash
just switch-kbd-control-install
```

This installs the restricted sudoers rules required by the background Kanata runtime.

## Daily usage

From repo root:

```bash
just switch-kbd
```

Pick:

- `kanata` to enable Kanata in background with keepalive
- `karabiner` to stop Kanata and restore Karabiner services

## Current config file

Main config path:

- `kanata/kanata.kbd`

### What this config currently changes

- `caps` -> Hyper (`Cmd+Ctrl+Option+Shift`)
- `tab`: tap = `tab`, hold = Hyper sans Shift (`Cmd+Ctrl+Option`)
- `left_shift`: tap/normal = `left_shift`, hold ≈ `Ctrl+A` tmux prefix
  - clavier AZERTY: Kanata émet `Ctrl+Q`, qui correspond à `Ctrl+A`
- physical `a` / Kanata `q` reste une touche normale pour éviter les `a` manqués ou doublés
- swap `grv` <-> `lsgt` pour l’inversion `<` / `@`

## Validation

Run idempotence checks:

```bash
just switch-kbd-idempotence
```

Expected: repeated apply of the same desired mode converges without drift.

## Troubleshooting

- Show current reconcile state:

```bash
just --justfile ~/dotfiles/_tools/keyboard-switch/justfile status
```

- If Kanata fails to start, inspect:

```bash
tail -n 80 ~/Library/Logs/kanata-lab/kanata.out.log
tail -n 80 ~/Library/Logs/kanata-lab/kanata.err.log
```

- If needed, re-run one-time sudoers install:

```bash
just switch-kbd-control-install
```
