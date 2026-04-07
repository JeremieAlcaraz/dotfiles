-- Tabline : tabby.nvim — style NyanVim
-- Remplace bufferline, affiche les tabs vim (contextes/workspaces)
-- Inspiré de _inspiration/_nvim-nyanvim/lua/plugins/bars/tabby.lua

-- Helper : palette selon le thème actif
local function get_colors()
  local name = vim.g.colors_name or "catppuccin-mocha"
  local ok, catppuccin = pcall(require, "catppuccin.palettes")
  if ok and name:find("catppuccin") then
    local flavour = name:find("frappe") and "frappe" or "mocha"
    return catppuccin.get_palette(flavour)
  end
  -- Fallback rose-pine dawn (clair)
  return {
    base    = "#faf4ed", mantle  = "#fffaf3", crust   = "#f2e9e1",
    surface0= "#f2e9e1", surface2= "#9893a5", overlay0= "#9893a5", overlay2= "#6e6a86",
    text    = "#575279", mauve   = "#907aa9", blue    = "#286983",
    yellow  = "#ea9d34", peach   = "#d7827e", teal    = "#56949f",
  }
end

return {
  {
    "nanozuki/tabby.nvim",
    name = "tabby",
    event = "VeryLazy",
    dependencies = {
      "nvim-tree/nvim-web-devicons",
    },
    config = function()

      -- Nom de session (auto-session optionnel, fallback sur cwd)
      local function get_session_name()
        local ok, lib = pcall(require, "auto-session.lib")
        if ok then
          local name = lib.current_session_name(true)
          if name and name ~= "" then
            local base = vim.fn.fnamemodify(name, ":t")
            local project, branch = string.match(base, "^(.-) %(%s*branch:%s*([^)]+)%)$")
            if project and branch and #branch > 0 then
              return " 󰆓 " .. project .. "~" .. branch
            end
            return " 󰆓 " .. base
          end
        end
        return " 󱙃 " .. vim.fn.fnamemodify(vim.fn.getcwd(), ":t")
      end

      -- Status grapple (optionnel)
      local function get_grapple_status()
        local ok, grapple = pcall(require, "grapple")
        if not ok then return "" end
        return grapple.statusline({ active = "[%s] ", inactive = "%s ", include_icon = true }) or ""
      end

      -- Nom du tab courant (fichier actif)
      local open_tabs = {}
      local function tab_name(tab)
        local api = require("tabby.module.api")
        local cur_win = api.get_tab_current_win(tab.id)
        if api.is_float_win(cur_win) then return "[Float]" end
        local bufnr = vim.fn.getwininfo(cur_win)[1].bufnr
        local bufinfo = vim.fn.getbufinfo(bufnr)[1]
        local name = vim.fn.fnamemodify(bufinfo.name, ":t")
        if name == "" then return "[Empty]" end
        if name:find("NvimTree") then return "[Explorer]" end
        if name == "NeogitStatus" then return "[Neogit]" end
        return name
      end

      -- Compteur tabs
      local function tab_count()
        local n = #vim.api.nvim_list_tabpages()
        if n >= 1 then
          return tostring(vim.api.nvim_tabpage_get_number(0)) .. "/" .. n .. " "
        end
      end

      -- Compteur fenêtres dans un tab
      local function window_count(tab)
        local api = require("tabby.module.api")
        return " " .. #api.get_tab_wins(tab.id)
      end

      require("tabby.tabline").set(function(line)
        local c = get_colors()
        local theme = {
          fill        = { fg = c.mauve,   bg = c.base },
          head        = { fg = c.mauve,   bg = c.base, style = "bold" },
          grapple     = { fg = c.yellow,  bg = c.base, style = "bold" },
          current_tab = { fg = c.blue,    bg = c.base, style = "italic" },
          tab         = { fg = c.overlay2, bg = c.base },
          win         = { fg = c.blue,    bg = c.base },
          tail        = { fg = c.mauve,   bg = c.base, style = "bold" },
        }
        return {
          {
            { get_session_name(), hl = theme.head, margin = " " },
            line.sep(" ", theme.head, theme.fill),
            { "󰓩 ", hl = theme.head },
            { tab_count(), hl = theme.head },
            line.sep("▒", theme.head, theme.fill),
          },
          line.tabs().foreach(function(tab)
            local hl = tab.is_current() and theme.current_tab or theme.tab
            return {
              tab.is_current() and " " or " ",
              tab_name(tab),
              { window_count(tab), hl = tab.is_current() and theme.win or theme.tab },
              line.sep(" ", hl, theme.fill),
              hl = hl,
              margin = " ",
            }
          end),
          line.sep(" ", theme.fill, theme.tail),
          { get_grapple_status(), hl = theme.grapple },
          line.spacer(),
          hl = { bg = c.base },
        }
      end, { buf_name = { mode = "unique" } })
    end,
  },
}
