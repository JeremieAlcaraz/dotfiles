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
    opts = {
      preview = {
        modes = { "n", "no", "c" },
        hybrid_modes = { "i" },
        debounce = 50,
      },
      headings = {
        enable = true,
        shift_width = 0,
        heading_1 = { style = "label", icon = "▶ " },
        heading_2 = { style = "label", icon = "▶▶ " },
        heading_3 = { style = "label", icon = "▶▶▶ " },
        heading_4 = { style = "label", icon = "▶▶▶▶ " },
        heading_5 = { style = "label", icon = "▶▶▶▶▶ " },
        heading_6 = { style = "label", icon = "▶▶▶▶▶▶ " },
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
