-- Force le répertoire de config Pi utilisé par les process lancés depuis Neovim (ex: pi.nvim).
-- Pourquoi: en shell interactif, `pi` est une fonction zsh qui injecte PI_CODING_AGENT_DIR,
-- mais Neovim lance le binaire directement (sans la fonction shell), donc on le fixe ici.
vim.env.PI_CODING_AGENT_DIR = "~/code/agents/harness/pi"

-- Définit le nom du colorscheme actif (utilisé par certains plugins pour détecter le thème)
vim.g.colors_name = "catppuccin"
vim.o.showtabline = 2  -- Toujours afficher la tabline (tabby)

-- Indique à LazyVim quel thème utiliser par défaut
vim.g.lazyvim_colorscheme = "catppuccin"

-- Définit la variante Catppuccin (latte, frappe, macchiato, mocha)
-- Ici "frappe" est utilisé par défaut si rien n'est défini ailleurs
vim.g.catppuccin_flavour = vim.g.catppuccin_flavour or "frappe"

-- =========================
-- THEME PERSISTÉ
-- =========================

-- Restore le thème sauvegardé après que lazy.nvim a chargé les plugins
vim.api.nvim_create_autocmd("User", {
  pattern = "VeryLazy",
  callback = function()
    require("utils.theme").restore()
  end,
})

-- =========================
-- AUTOCOMPLÉTION (désactivé)
-- =========================

-- Options de complétion :
-- menu        → affiche le menu
-- menuone     → affiche même avec une seule suggestion
-- noinsert    → n'insère rien automatiquement
-- vim.opt.completeopt = "menu,menuone,noinsert"

-- Active l'autocomplétion automatique dès qu'on entre en mode insertion
-- vim.api.nvim_create_autocmd("InsertEnter", {
--   callback = function()
--     require("cmp").setup({
--       completion = {
--         autocomplete = {
--           -- Déclenche la complétion à chaque changement de texte
--           require("cmp").TriggerEvent.TextChanged,
--         },
--       },
--     })
--   end,
-- })

-- =========================
-- OPTIONS GÉNÉRALES
-- =========================

-- Utilise le clipboard système (+ registre principal)
-- Permet de copier/coller entre Neovim et le système (Mac ici)
vim.opt.clipboard = "unnamedplus"

-- Active les folds basés sur une expression (ici Treesitter)
vim.opt.foldmethod = "expr"

-- Active l'historique d'undo persistant (sur disque)
-- Permet de retrouver les undo même après fermeture de Neovim
vim.opt.undofile = true

-- Utilise Treesitter pour calculer les folds automatiquement
vim.opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"

-- Ouvre tous les folds par défaut (99 = niveau très profond)
vim.opt.foldlevel = 99

-- Active le système de folding
vim.opt.foldenable = true
vim.opt.undofile = true -- undo persistant même après fermeture

-- Wrapping visuel des longues lignes (sans couper les mots n'importe comment)
vim.opt.wrap = true
vim.opt.linebreak = true
vim.opt.breakindent = true
-- =========================
-- CLIPBOARD CUSTOM (MACOS)
-- =========================

-- Override du provider clipboard pour forcer pbcopy/pbpaste
-- Utile si Neovim ne détecte pas correctement le clipboard système
vim.g.clipboard = {
  name = "system",
  copy = {
    ["+"] = "pbcopy", -- registre principal
    ["*"] = "pbcopy", -- registre secondaire
  },
  paste = {
    ["+"] = "pbpaste",
    ["*"] = "pbpaste",
  },
}

-- =========================
-- FILETYPES CUSTOM
-- =========================

-- Associe les fichiers .mdx au filetype markdown
-- Permet d’avoir highlighting + plugins markdown compatibles MDX
vim.filetype.add({
  extension = {
    mdx = "markdown",
  },
})
