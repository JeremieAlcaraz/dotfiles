-- markview.nvim — alternative à render-markdown.nvim
-- Issue #24 : test comparatif
-- https://github.com/OXY2DEV/markview.nvim

return {
  {
    "OXY2DEV/markview.nvim",
    lazy = false,
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
      "nvim-tree/nvim-web-devicons",
    },
    keys = {
      { "<leader>mp", "<cmd>Markview splitOpen<cr>", desc = "Markview split preview", ft = "markdown" },
      { "<leader>mt", "<cmd>Markview toggle<cr>",     desc = "Markview toggle",        ft = "markdown" },
    },
    config = function(_, opts)
      local function set_heading_hls()
        -- Catppuccin Mocha — opacité simulée en mélangeant fg avec base (#1e1e2e)
        local c = {
          mauve   = "#cba6f7", blue  = "#89b4fa",
          teal    = "#94e2d5", peach = "#fab387",
          green   = "#a6e3a1", sky   = "#89dceb",
          -- backgrounds : mélange couleur+base pour simuler opacity
          bg1 = "#2a2040",  -- mauve@20% sur base
          bg2 = "#1e2840",  -- blue@20% sur base
          bg3 = "#1e2a2a",  -- teal@20% sur base
          bg4 = "#2a2218",  -- peach@15% sur base
          bg5 = "#1e2a1e",  -- green@15% sur base
          bg6 = "#1e2428",  -- sky@15% sur base
        }
        -- Override les groupes markview natifs
        vim.api.nvim_set_hl(0, "MarkviewHeading1",     { fg = c.mauve, bg = c.bg1, bold = true })
        vim.api.nvim_set_hl(0, "MarkviewHeading2",     { fg = c.blue,  bg = c.bg2, bold = true })
        vim.api.nvim_set_hl(0, "MarkviewHeading3",     { fg = c.teal,  bg = c.bg3, bold = true })
        vim.api.nvim_set_hl(0, "MarkviewHeading4",     { fg = c.peach, bg = c.bg4 })
        vim.api.nvim_set_hl(0, "MarkviewHeading5",     { fg = c.green, bg = c.bg5 })
        vim.api.nvim_set_hl(0, "MarkviewHeading6",     { fg = c.sky,   bg = c.bg6 })
        vim.api.nvim_set_hl(0, "MarkviewHeading1Sign", { fg = c.mauve, bold = true })
        vim.api.nvim_set_hl(0, "MarkviewHeading2Sign", { fg = c.blue,  bold = true })
      end

      set_heading_hls()
      -- Persist après changement de colorscheme
      vim.api.nvim_create_autocmd("ColorScheme", {
        callback = set_heading_hls,
      })

      require("markview").setup(opts)
    end,
    opts = {
      preview = {
        modes = { "n", "no", "c" },
        hybrid_modes = { "i" },
        debounce = 50,
      },
      headings = {
        enable = true,
        shift_width = 0,
        heading_1 = { style = "label", icon = "▶  ",  hl = "MarkviewHeading1", sign_hl = "MarkviewHeading1Sign" },
        heading_2 = { style = "label", icon = "▶▶ ",  hl = "MarkviewHeading2", sign_hl = "MarkviewHeading2Sign" },
        heading_3 = { style = "label", icon = "▶▶▶ ", hl = "MarkviewHeading3" },
        heading_4 = { style = "label", icon = "▶▶▶▶ ",hl = "MarkviewHeading4" },
        heading_5 = { style = "label", icon = "▶▶▶▶▶ ",hl = "MarkviewHeading5" },
        heading_6 = { style = "label", icon = "▶▶▶▶▶▶ ",hl = "MarkviewHeading6" },
      },
      code_blocks = {
        enable = true,
        style = "block",
        min_width = 80,
        pad_amount = 3,
      },
      inline_codes = { enable = true },
      -- Tables : defaults markview (round borders, virt_lines)
      tables = {
        enable = true,
        strict = true,
        block_decorator = false,
        use_virt_lines = false,
      },
      list_items = {
        enable = true,
        marker_minus = { add_padding = true, text = "◉" },
        marker_plus  = { add_padding = true, text = "●" },
        marker_star  = { add_padding = true, text = "○" },
      },
      checkboxes = {
        enable = true,
        checked   = { text = "✔", hl = "MarkviewCheckboxChecked" },
        unchecked = { text = "✘", hl = "MarkviewCheckboxUnchecked" },
      },
      markdown_inline = {
        enable = true,
        hyperlinks = {
          enable = true,
          default = { icon = " ", hl = "MarkviewHyperlink" },
        },
        images = {
          enable = true,
          default = { icon = "󰥶 ", hl = "MarkviewImage" },
        },
      },
      horizontal_rules = { enable = true },
    },
  },
}
