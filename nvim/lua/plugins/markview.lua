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
      local function set_markview_hls()
        pcall(function()
          require("markview.highlights").setup()
        end)

        local c = {
          mauve = "#cba6f7", peach = "#fab387",
          teal  = "#94e2d5", green = "#a6e3a1", sky = "#89dceb",
          bg1 = "#3b2257", bg2 = "#2e2010", bg3 = "#0f2a28",
          bg4 = "#2a1f14", bg5 = "#152515", bg6 = "#141e2a",
        }
        vim.api.nvim_set_hl(0, "MarkviewHeading1",     { fg = c.mauve, bg = c.bg1, bold = true })
        vim.api.nvim_set_hl(0, "MarkviewHeading2",     { fg = c.peach, bg = c.bg2, bold = true })
        vim.api.nvim_set_hl(0, "MarkviewHeading3",     { fg = c.teal,  bg = c.bg3, bold = true })
        vim.api.nvim_set_hl(0, "MarkviewHeading4",     { fg = c.peach, bg = c.bg4 })
        vim.api.nvim_set_hl(0, "MarkviewHeading5",     { fg = c.green, bg = c.bg5 })
        vim.api.nvim_set_hl(0, "MarkviewHeading6",     { fg = c.sky,   bg = c.bg6 })
        vim.api.nvim_set_hl(0, "MarkviewHeading1Sign", { fg = c.mauve, bold = true })
        vim.api.nvim_set_hl(0, "MarkviewHeading2Sign", { fg = c.peach, bold = true })
      end

      require("markview").setup(opts)

      -- Appliquer nos hls après markview.setup (sinon markview les écrase au démarrage)
      set_markview_hls()

      -- Gradient rose (#f38ba8) → bleu (#89b4fa) pour les horizontal rules
      local gradient = {
        "#f38ba8", "#e896b0", "#d8a2b8",
        "#c9adc0", "#b9b8c8", "#a9c3d0",
        "#9acedd", "#8ab9e8", "#89b4fa",
      }
      for i, color in ipairs(gradient) do
        vim.api.nvim_set_hl(0, "MarkviewGradient" .. i, { fg = color })
      end

      local group = vim.api.nvim_create_augroup("MarkviewHeadingHls", { clear = true })
      vim.api.nvim_create_autocmd({ "ColorScheme", "FileType" }, {
        group = group,
        pattern = { "*", "markdown" },
        callback = function()
          vim.schedule(set_markview_hls)
        end,
      })
    end,
    opts = {
      preview = {
        modes = { "n", "no", "c" },
        hybrid_modes = { "i" },
        debounce = 50,
      },
      -- ⚠ markview lit spec["markdown"]["headings"], pas spec["headings"]
      markdown = {
        enable = true,
        headings = {
          enable = true,
          shift_width = 0,
          heading_1 = { style = "icon", icon = "▶   ", icon_hl = "MarkviewHeading1Sign", hl = "MarkviewHeading1", sign = "▶ ", sign_hl = "MarkviewHeading1Sign" },
          heading_2 = { style = "icon", icon = "▶▶  ", icon_hl = "MarkviewHeading2Sign", hl = "MarkviewHeading2", sign = "▶ ", sign_hl = "MarkviewHeading2Sign" },
          heading_3 = { style = "icon", icon = "▶▶▶ ", icon_hl = "MarkviewHeading3",     hl = "MarkviewHeading3" },
          heading_4 = { style = "icon", icon = "▶▶▶▶",  icon_hl = "MarkviewHeading4",   hl = "MarkviewHeading4" },
          heading_5 = { style = "icon", icon = "▶▶▶▶▶",  icon_hl = "MarkviewHeading5",  hl = "MarkviewHeading5" },
          heading_6 = { style = "icon", icon = "▶▶▶▶▶▶", icon_hl = "MarkviewHeading6",  hl = "MarkviewHeading6" },
        },
        code_blocks = {
          enable = true,
          style = "block",
          min_width = 80,
          pad_amount = 3,
        },
        inline_codes = { enable = true },
        tables = {
          enable = true,
          strict = true,
          block_decorator = true,
          use_virt_lines = true,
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
        horizontal_rules = { enable = true },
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
    },
  },
}
