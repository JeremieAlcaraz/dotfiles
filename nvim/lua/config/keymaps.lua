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

-- PKM commands (#61)
local pkm_root = "~/code/pkm"
local pkm_new_script = pkm_root .. "/_tools/scripts/new-from-template.py"
local pkm_promote_script = pkm_root .. "/_tools/scripts/promote-to-knowledge.py"

local function run_system(cmd)
  return vim.system(cmd, { text = true }):wait()
end

local function pkm_new_from_template()
  vim.ui.select({ "resource", "knowledge", "person" }, { prompt = "PKM template type" }, function(note_type)
    if not note_type then
      return
    end
    vim.ui.input({ prompt = "Title: " }, function(title)
      if not title or vim.trim(title) == "" then
        vim.notify("PKM: title is required", vim.log.levels.WARN)
        return
      end

      local result = run_system({ "uv", "run", "--script", pkm_new_script, "--type", note_type, "--title", vim.trim(title) })
      if result.code ~= 0 then
        local err = (result.stderr and result.stderr ~= "") and result.stderr or result.stdout or "new-from-template failed"
        vim.notify(err, vim.log.levels.ERROR)
        return
      end

      local lines = vim.split(result.stdout or "", "\n", { trimempty = true })
      local path = lines[#lines]
      if not path or path == "" then
        vim.notify("PKM: create script did not return a path", vim.log.levels.ERROR)
        return
      end

      vim.cmd("edit " .. vim.fn.fnameescape(path))
      vim.notify("PKM: created " .. vim.fn.fnamemodify(path, ":t"), vim.log.levels.INFO)
    end)
  end)
end

local function pkm_promote_checklist_passed()
  local checks = {
    "Explicable avec mes mots",
    "Cas d'usage concret identifié",
    "Exemple perso ajouté",
    "Limite/piège documenté",
  }

  local score = 0
  for _, label in ipairs(checks) do
    local choice = vim.fn.confirm(label .. " ?", "&Y\n&N", 2)
    if choice == 1 then
      score = score + 1
    end
  end

  if score < 2 then
    vim.notify(string.format("PKM: promotion bloquée (%d/4, minimum 2)", score), vim.log.levels.WARN)
    return false
  end

  return true
end

local function pkm_promote_current()
  local current = vim.fn.expand("%:p")
  if current == "" then
    vim.notify("PKM: no current file", vim.log.levels.WARN)
    return
  end

  local content_root = pkm_root .. "/content/"
  if not vim.startswith(current, content_root) then
    vim.notify("PKM: promote is only allowed from content/", vim.log.levels.WARN)
    return
  end

  if not pkm_promote_checklist_passed() then
    return
  end

  local result = run_system({ "uv", "run", "--script", pkm_promote_script, current })
  if result.code ~= 0 then
    local err = (result.stderr and result.stderr ~= "") and result.stderr or result.stdout or "promote-to-knowledge failed"
    vim.notify(err, vim.log.levels.ERROR)
    return
  end

  local lines = vim.split(result.stdout or "", "\n", { trimempty = true })
  local new_path = lines[#lines]
  if not new_path or new_path == "" then
    vim.notify("PKM: promote script did not return destination", vim.log.levels.ERROR)
    return
  end

  if new_path ~= current then
    local old_buf = vim.api.nvim_get_current_buf()
    vim.cmd("edit " .. vim.fn.fnameescape(new_path))
    if vim.api.nvim_buf_is_valid(old_buf) then
      vim.api.nvim_buf_delete(old_buf, { force = true })
    end
  else
    vim.cmd("edit")
  end

  vim.notify("PKM: promoted metadata updated for " .. vim.fn.fnamemodify(new_path, ":t"), vim.log.levels.INFO)
end

vim.api.nvim_create_user_command("PkmNewFromTemplate", pkm_new_from_template, {})
vim.api.nvim_create_user_command("PkmPromote", pkm_promote_current, {})

keymap.set("n", "<leader>nt", "<cmd>PkmNewFromTemplate<CR>", { desc = "PKM new from template" })
keymap.set("n", "<leader>np", "<cmd>PkmPromote<CR>", { desc = "PKM promote note -> knowledge metadata" })

-- Delete current note with confirmation, then go to dashboard
local function pkm_delete_current_file()
  local current = vim.fn.expand("%:p")
  if current == "" then
    vim.notify("PKM: no current file", vim.log.levels.WARN)
    return
  end

  if vim.bo.modified then
    vim.notify("PKM: buffer has unsaved changes", vim.log.levels.WARN)
    return
  end

  local filename = vim.fn.fnamemodify(current, ":t")
  local choice = vim.fn.confirm(string.format("Delete %s?", filename), "&Yes\n&No", 2)
  if choice ~= 1 then
    return
  end

  local ok, err = os.remove(current)
  if not ok then
    vim.notify("PKM: delete failed: " .. tostring(err), vim.log.levels.ERROR)
    return
  end

  local old_buf = vim.api.nvim_get_current_buf()
  if vim.api.nvim_buf_is_valid(old_buf) then
    vim.api.nvim_buf_delete(old_buf, { force = true })
  end

  local opened_dashboard = false
  if _G.Snacks and _G.Snacks.dashboard then
    local dashboard = _G.Snacks.dashboard
    if type(dashboard) == "table" and type(dashboard.open) == "function" then
      opened_dashboard = pcall(dashboard.open)
    elseif type(dashboard) == "function" then
      opened_dashboard = pcall(dashboard)
    end
  end

  if not opened_dashboard then
    pcall(vim.cmd, "Dashboard")
    if vim.fn.bufname("%") ~= "" then
      vim.cmd("enew")
    end
  end

  vim.notify("PKM: deleted " .. filename, vim.log.levels.INFO)
end

keymap.set("n", "<leader>nd", pkm_delete_current_file, { desc = "PKM delete current note" })
