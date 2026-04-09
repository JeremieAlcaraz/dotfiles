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

- `caps`: tap = `esc`, hold = `left_control`
- Home row mods (tap/hold):
  - `a` -> tap `d`, hold `left_shift`
  - `s` -> tap `f`, hold `left_control`
  - `d` -> tap `s`, hold `left_alt`
  - `f` -> tap `a`, hold `left_command`
  - `j` -> tap `;`, hold `right_command`
  - `k` -> tap `l`, hold `right_alt`
  - `l` -> tap `j`, hold `right_control`
  - `;` -> tap `k`, hold `right_shift`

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
