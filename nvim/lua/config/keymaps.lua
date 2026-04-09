-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
--
--

-- TEST TEMPORAIRE - Ne touche pas au K existant
--vim.keymap.set("n", "<leader>h", function()
--require("config.custom-docs").show_documentation()
--end, { desc = "Show custom documentation" })
--TODO: In progress devaslife
local keymap = vim.keymap
local opts = { noremap = true, silent = true }

-- Escape insert mode sans déplacer le curseur
-- jk = fallback quand Karabiner rate la détection simultanée
-- <Esc> remappé pour éviter le recul du curseur (comportement natif de Neovim)
keymap.set("i", "jk", "<C-\\><C-n>", { noremap = true, silent = true, desc = "Escape insert mode" })
keymap.set("i", "<Esc>", "<C-\\><C-n>", { noremap = true, silent = true, desc = "Escape insert mode" })

-- Delete a word backwards
keymap.set("n", "dw", "vb_d")

-- Split window
keymap.set("n", "ss", ":split<Return>", opts)
keymap.set("n", "sv", ":vsplit<Return>", opts)

-- Tab navigation (workflow tabby)
keymap.set("n", "]t", ":tabnext<CR>",     { noremap = true, silent = true, desc = "Next tab" })
keymap.set("n", "[t", ":tabprevious<CR>", { noremap = true, silent = true, desc = "Prev tab" })
keymap.set("n", "<leader>tn", ":tabnew<CR>",   { noremap = true, silent = true, desc = "New tab" })
keymap.set("n", "<leader>tc", ":tabclose<CR>", { noremap = true, silent = true, desc = "Close tab" })

-- Move window
keymap.set("n", "sh", "<C-w>h")
keymap.set("n", "sk", "<C-w>k")
keymap.set("n", "sj", "<C-w>j")
keymap.set("n", "sl", "<C-w>l")

-- Todoux image picker
keymap.set("n", "<leader>@", function()
  require("telescope.pickers.todoux").open_picker()
end, { desc = "󰋩 Todoux image picker" })

-- Copie le chemin absolu du fichier courant dans le presse-papiers système.
keymap.set("n", "<leader>cp", function()
  local path = vim.fn.expand("%:p")
  vim.fn.setreg("+", path)
  print("Copied: " .. path)
end, { desc = "Copy absolute file path" })

-- Insert markdown link [text](link)
keymap.set("n", "<leader>ml", function()
  local function normalize_input(value)
    if value == nil then return "" end
    value = value:gsub("%z", ""):gsub("[\r\n]", "")
    value = value:gsub("^%s+", ""):gsub("%s+$", "")
    return value
  end

  local clipboard = normalize_input(vim.fn.getreg("+"))
  vim.ui.input({
    prompt = "Lien (URL): ",
    default = clipboard ~= "" and clipboard or nil,
  }, function(link)
    if not link then return end
    link = normalize_input(link)
    if link == "" then return end
    vim.ui.input({
      prompt = "Texte affiché: ",
    }, function(text)
      if not text then return end
      text = normalize_input(text)
      if text == "" then return end
      local formatted_link = string.format("[%s](%s)", text, link)
      vim.api.nvim_put({ formatted_link }, "c", true, true)
    end)
  end)
end, { desc = "Insert markdown link" })

-- Toggle NOTES mode for current buffer (s/b/l operators)
keymap.set("n", "<leader>nm", function()
  require("config.notes_mode").toggle()
end, { desc = "Toggle Notes Mode" })
