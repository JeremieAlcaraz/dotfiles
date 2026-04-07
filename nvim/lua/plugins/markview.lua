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
    opts = {
      preview = {
        modes = { "n", "no", "c" },
        hybrid_modes = { "i" },
        debounce = 50,
      },
      headings = {
        enable = true,
        shift_width = 0,
        heading_1 = {
          style = "label",
          sign = "▶ ",
          sign_hl = "MarkviewHeading1Sign",
          icon = "▶ ",
          icon_hl = "MarkviewHeading1",
          hl = "MarkviewHeading1",
        },
        heading_2 = {
          style = "label",
          icon = "▶▶ ",
          icon_hl = "MarkviewHeading2",
          hl = "MarkviewHeading2",
        },
        heading_3 = {
          style = "label",
          icon = "▶▶▶ ",
          icon_hl = "MarkviewHeading3",
          hl = "MarkviewHeading3",
        },
        heading_4 = { style = "label", icon = "▶▶▶▶ " },
        heading_5 = { style = "label", icon = "▶▶▶▶▶ " },
        heading_6 = { style = "label", icon = "▶▶▶▶▶▶ " },
      },
      code_blocks = {
        enable = true,
        style = "block",
        border = "┌",
        border_hl = "MarkviewCode",
        info_hl = "MarkviewCodeInfo",
        min_width = 80,
        pad_amount = 3,
      },
      inline_codes = { enable = true },
      tables = {
        enable = true,
        text = {
          top_left     = "╭", top_mid     = "┬", top_right     = "╮",
          row_left     = "├", row_mid     = "┼", row_right     = "┤",
          mid_left     = "│", mid_right   = "│",
          bottom_left  = "╰", bottom_mid  = "┴", bottom_right  = "╯",
          top          = "─", bottom      = "─", mid           = "─",
          header_left  = "│", header_mid  = "│", header_right  = "│",
        },
      },
      list_items = {
        enable = true,
        marker_minus  = { add_padding = true, text = "◉" },
        marker_plus   = { add_padding = true, text = "●" },
        marker_star   = { add_padding = true, text = "○" },
      },
      checkboxes = {
        enable = true,
        checked   = { text = "✔", hl = "MarkviewCheckboxChecked" },
        unchecked = { text = "✘", hl = "MarkviewCheckboxUnchecked" },
      },
      links = {
        enable = true,
        hyperlinks = {
          icon = " ",
          icon_hl = "MarkviewHyperlink",
          hl = "MarkviewHyperlink",
        },
        images = {
          icon = "󰥶 ",
          icon_hl = "MarkviewImage",
          hl = "MarkviewImage",
        },
      },
      horizontal_rules = { enable = true },
    },
  },
}
