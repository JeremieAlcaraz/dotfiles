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
      -- Catppuccin Mocha palette
      local c = {
        mauve   = "#cba6f7", blue    = "#89b4fa",
        teal    = "#94e2d5", peach   = "#fab387",
        green   = "#a6e3a1", sky     = "#89dceb",
        surface0= "#313244", surface1= "#45475a",
        surface2= "#585b70", base    = "#1e1e2e",
        text    = "#cdd6f4",
      }

      -- Highlights headings : fg bold + background dégradé
      vim.api.nvim_set_hl(0, "MarkviewH1", { fg = c.mauve,  bg = c.surface0, bold = true })
      vim.api.nvim_set_hl(0, "MarkviewH2", { fg = c.blue,   bg = c.surface0, bold = true })
      vim.api.nvim_set_hl(0, "MarkviewH3", { fg = c.teal,   bg = c.surface1, bold = true })
      vim.api.nvim_set_hl(0, "MarkviewH4", { fg = c.peach,  bg = c.surface1 })
      vim.api.nvim_set_hl(0, "MarkviewH5", { fg = c.green,  bg = c.surface2 })
      vim.api.nvim_set_hl(0, "MarkviewH6", { fg = c.sky,    bg = c.surface2 })

      -- Icônes headings
      vim.api.nvim_set_hl(0, "MarkviewH1Icon", { fg = c.mauve,  bold = true })
      vim.api.nvim_set_hl(0, "MarkviewH2Icon", { fg = c.blue,   bold = true })
      vim.api.nvim_set_hl(0, "MarkviewH3Icon", { fg = c.teal,   bold = true })
      vim.api.nvim_set_hl(0, "MarkviewH4Icon", { fg = c.peach })
      vim.api.nvim_set_hl(0, "MarkviewH5Icon", { fg = c.green })
      vim.api.nvim_set_hl(0, "MarkviewH6Icon", { fg = c.sky })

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
        heading_1 = { style = "label", icon = "󰼏  ", icon_hl = "MarkviewH1Icon", hl = "MarkviewH1" },
        heading_2 = { style = "label", icon = "󰎨  ", icon_hl = "MarkviewH2Icon", hl = "MarkviewH2" },
        heading_3 = { style = "label", icon = "󰼑  ", icon_hl = "MarkviewH3Icon", hl = "MarkviewH3" },
        heading_4 = { style = "label", icon = "󰎲  ", icon_hl = "MarkviewH4Icon", hl = "MarkviewH4" },
        heading_5 = { style = "label", icon = "󰼓  ", icon_hl = "MarkviewH5Icon", hl = "MarkviewH5" },
        heading_6 = { style = "label", icon = "󰎴  ", icon_hl = "MarkviewH6Icon", hl = "MarkviewH6" },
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
