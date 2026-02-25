# dotfiles

My macOS development environment: a keyboard-driven, terminal-first setup built
around zsh, Neovim and tmux, with a tiling window manager and declarative secrets.

## Highlights

- **Modular zsh** — numbered modules (`zsh/modules/01-options.zsh` → `99-…`), a small
  phase-aware plugin system (`zsh/plugin-system`) and focused helper functions
  (fzf pickers, sesh sessions, git helpers).
- **Neovim** — LazyVim-based config with custom Telescope pickers, Markdown
  tooling and AI assistants (`nvim/`).
- **tmux** — hardened config with crash-safe session snapshots, JSON restore,
  popups (URL picker, path opener, session switcher) and a launchd watchdog (`tmux/`).
- **Tiling on macOS** — AeroSpace + SketchyBar (Lua) + Hammerspoon, with
  Karabiner / Kanata keyboard layers.
- **Terminals** — kitty, WezTerm, Ghostty and Zellij configs, all Catppuccin-themed.
- **CLI toolbox** — yazi, superfile, broot, television, navi cheatsheets, bat,
  fd, ripgrep, starship, nushell.
- **Declarative secrets** — nothing secret is committed. `*.tpl` files contain
  `op://` references and `just env` renders them with the 1Password CLI.

## Layout

| Path | What it holds |
|---|---|
| `zsh/`, `nushell/`, `starship/` | Shells and prompt |
| `nvim/` | Neovim (LazyVim) |
| `tmux/`, `zellij/`, `sesh/` | Multiplexers and session management |
| `kitty/`, `wezterm/`, `ghostty/` | Terminal emulators |
| `aerospace/`, `sketchybar/`, `hammerspoon/` | Window management and status bar |
| `karabiner/`, `kanata/` | Keyboard remapping |
| `yazi/`, `superfile/`, `broot/`, `television/`, `navi/`, … | CLI tools |
| `install.conf.yaml`, `install` | [Dotbot](https://github.com/anishathalye/dotbot) symlink map |
| `Brewfile`, `scripts/bootstrap-brew.sh` | Homebrew packages |
| `justfile` | Day-to-day tasks |

## Usage

```bash
git clone https://github.com/JeremieAlcaraz/dotfiles ~/dotfiles
cd ~/dotfiles
just bootstrap-brew     # install Homebrew packages
just dotbot-dry-run     # preview symlinks
just dotbot-apply       # create symlinks
just env                # optional: render secrets from 1Password
```

Read before applying: these configs reflect my own machine and habits. Treat them
as a reference to borrow from rather than a drop-in setup.

Third-party zsh/tmux/zellij plugins are not vendored here; install them from
their upstream repositories.

## License

[MIT](LICENSE)
