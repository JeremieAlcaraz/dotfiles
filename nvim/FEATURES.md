# Neovim Features

## Avante ACP Providers

- Provider par défaut: `pi` (via `pi-acp`)
- Pi ACP est lancé via wrapper: `scripts/pi-acp-wrapper.sh` (charge `zsh -lc` + `cwd` forcé `~/code/agents/harness/pi`)
- Fallback disponible: `codex` (via `@zed-industries/codex-acp`)
- Switch dans Neovim: `:AvanteSwitchProvider`
- Pré-requis Pi ACP: `pi` installé + Node 22+
- Test rapide: `:AvanteChat`, puis vérifier les tool calls (read/edit)


## File Explorer

| Tool | Role |
|---|---|
| Snacks Explorer | Ouvre un explorateur de fichiers en arbre. `\<leader>e` ouvre sur la racine du projet (root), `\<leader>E` ouvre sur le dossier courant (cwd). |
| Oil | Ouvre le dossier parent dans une vue type gestionnaire de fichiers directement dans le buffer. |

| Tool | Keybindings |
|---|---|
| Snacks Explorer | `\<leader>e`, `\<leader>E`, `\<leader>fe`, `\<leader>fE` |
| Oil | `-` |

| Tool | Config Paths |
|---|---|
| Snacks Explorer | `~/dotfiles/nvim/lua/plugins/dashboard.lua` (declaration), `~/.local/share/nvim/lazy/LazyVim/lua/lazyvim/plugins/extras/editor/snacks_explorer.lua` (keybindings) |
| Oil | `~/dotfiles/nvim/lua/plugins/oil.lua` (declaration, keybindings) |
