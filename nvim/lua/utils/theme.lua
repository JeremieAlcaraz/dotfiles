-- Theme cycle: catppuccin-frappe → nyanvim (catppuccin-mocha) → rose-pine-dawn
-- Usage: require("utils.theme").toggle()
--        require("utils.theme").restore()

local M = {}

local state_file = vim.fn.stdpath("state") .. "/theme"

local themes = {
  {
    name = "catppuccin-frappe",
    label = "🫐 Catppuccin Frappe",
    load = function()
      require("catppuccin").setup({ flavour = "frappe" })
      vim.cmd.colorscheme("catppuccin")
    end,
  },
  {
    name = "catppuccin-mocha",
    label = "🌙 NyanVim (Catppuccin Mocha)",
    load = function()
      require("catppuccin").setup({ flavour = "mocha" })
      vim.cmd.colorscheme("catppuccin")
    end,
  },
  {
    name = "rose-pine-dawn",
    label = "🌅 Rosé Pine Dawn",
    load = function()
      require("lazy").load({ plugins = { "rose-pine" } })
      local ok, rosepine = pcall(require, "rose-pine")
      if not ok then
        vim.notify("rose-pine not installed yet — run :Lazy sync", vim.log.levels.WARN)
        return
      end
      rosepine.setup({ variant = "dawn" })
      vim.cmd.colorscheme("rose-pine")
    end,
  },
}

--- Get current theme index from state file or default to 2 (nyanvim)
local function get_current_index()
  local f = io.open(state_file, "r")
  if f then
    local saved = f:read("*l")
    f:close()
    if saved then
      for i, t in ipairs(themes) do
        if t.name == saved then
          return i
        end
      end
    end
  end
  return 2 -- NyanVim Mocha par défaut
end

--- Save current theme name to state file
local function save(index)
  local f = io.open(state_file, "w")
  if f then
    f:write(themes[index].name)
    f:close()
  end
end

--- Apply theme by index
local function apply(index)
  themes[index].load()
  vim.g.colors_name = themes[index].name
  vim.g.lazyvim_colorscheme = themes[index].name
  -- Refresh bufferline highlights
  local ok, bl = pcall(require, "bufferline")
  if ok then
    if themes[index].name:find("catppuccin") then
      -- Catppuccin a une intégration dédiée bufferline
      local ok2, ctp_bl = pcall(require, "catppuccin.special.bufferline")
      if ok2 then
        bl.setup({ highlights = ctp_bl.get_theme() })
      end
    else
      -- Pour les autres thèmes, reset bufferline sans highlights custom
      bl.setup({})
    end
  end
  -- Force un re-render complet de la tabline
  vim.cmd("redrawtabline")
end

local current_index = get_current_index()

--- Restore persisted theme (called on VeryLazy from config/options.lua)
function M.restore()
  apply(current_index)
end

--- Cycle to next theme
function M.toggle()
  current_index = (current_index % #themes) + 1
  apply(current_index)
  save(current_index)
  vim.notify("🎨 Theme: " .. themes[current_index].label, vim.log.levels.INFO)
end

--- Register :ThemeToggle user command
function M.register_command()
  vim.api.nvim_create_user_command("ThemeToggle", function()
    M.toggle()
  end, { desc = "Cycle themes: catppuccin-frappe → nyanvim → rose-pine-dawn" })
end

return M
