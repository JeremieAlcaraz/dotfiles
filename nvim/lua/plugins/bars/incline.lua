-- Incline : filename overlay flottant top-right par fenêtre
-- Remplace le winbar, s'adapte au thème actif
-- Inspiré de _inspiration/_nvim-nyanvim/lua/plugins/bars/incline.lua

-- Helper : palette selon le thème actif
local function get_colors()
  local name = vim.g.colors_name or "catppuccin-mocha"
  local ok, catppuccin = pcall(require, "catppuccin.palettes")
  if ok and name:find("catppuccin") then
    local flavour = name:find("frappe") and "frappe" or "mocha"
    local c = catppuccin.get_palette(flavour)
    return { base = c.base, blue = c.blue, peach = c.peach, surface2 = c.surface2 }
  end
  -- Fallback rose-pine dawn
  return { base = "#faf4ed", blue = "#286983", peach = "#d7827e", surface2 = "#9893a5" }
end

return {
  {
    "b0o/incline.nvim",
    name = "incline",
    event = "VeryLazy",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      local devicons = require("nvim-web-devicons")

      local function darken_color(color, amount)
        local ok, darken = pcall(require, "catppuccin.utils.colors")
        if ok then return darken.darken(color, amount) end
        return color
      end

      require("incline").setup({
        ignore = {
          floating_wins = false,
          wintypes = function(winid, wintype)
            -- Support zen-mode (optionnel)
            local zen_view = package.loaded["zen-mode.view"]
            if zen_view and zen_view.is_open() then
              return winid ~= zen_view.win
            end
            return wintype ~= ""
          end,
        },
        window = {
          padding = 0,
          margin = { horizontal = 1, vertical = 0 },
        },
        render = function(props)
          local c = get_colors()
          local filename = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(props.buf), ":t")
          if filename == "" then filename = "[No Name]" end

          local ft_icon = devicons.get_icon(filename)
          local modified = vim.bo[props.buf].modified

          -- Grapple status (optionnel)
          local grapple_text = " "
          local ok, grapple = pcall(require, "grapple")
          if ok then
            local status = grapple.name_or_index() or ""
            if status ~= "" then
              grapple_text = " 󰛢" .. status .. " "
            end
          end

          -- Couleur selon état
          local color = modified
            and (props.focused and c.peach or darken_color(c.peach, 0.3))
            or (props.focused and c.blue or c.surface2)

          return {
            ft_icon and { " ", ft_icon, guifg = color, guibg = "none" } or "",
            { " ", filename, gui = "italic,bold", guifg = color, guibg = "none" },
            { props.focused and grapple_text or " ", gui = "bold", guifg = color, guibg = "none" },
            guibg = c.base,
          }
        end,
      })
    end,
  },
}
