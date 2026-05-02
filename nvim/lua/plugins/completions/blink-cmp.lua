return {
  {
    "saghen/blink.compat",
    event = "VeryLazy",
  },
  {
    "saghen/blink.cmp",
    event = "VeryLazy",
    version = "1.*",
    dependencies = {
      "rafamadriz/friendly-snippets",
      "nvim-mini/mini.snippets",
      "Kaiser-Yang/blink-cmp-avante",
    },
    config = function()
      require("blink.cmp").setup({
        appearance = { nerd_font_variant = "normal" },
        snippets = { preset = "mini_snippets" },
        keymap = {
          preset = "enter",
          ["<Tab>"] = {},
          ["<S-Tab>"] = {},
          ["<C-p>"] = { "select_prev", "fallback_to_mappings" },
          ["<C-n>"] = { "select_next", "fallback_to_mappings" },
          ["<C-j>"] = { "snippet_forward", "fallback" },
          ["<C-k>"] = { "snippet_backward", "fallback" },
          ["<Esc>"] = { "hide", "fallback" },
        },
        signature = {
          enabled = false,
          window = {
            show_documentation = true,
            border = {
              { "󰙎", "WarningMsg" },
              "─",
              "╮",
              "│",
              "╯",
              "─",
              "╰",
              "│",
            },
            winhighlight = "Normal:Pmenu,CursorLine:PmenuSel,Search:None",
          },
        },
        cmdline = {
          enabled = true,
          keymap = { preset = "inherit" },
          completion = {
            list = { selection = { preselect = false } },
            menu = { auto_show = true },
            ghost_text = { enabled = false },
          },
        },
        completion = {
          list = {
            selection = {
              preselect = false,
              auto_insert = false,
            },
          },
          menu = {
            border = {
              { "󱐋", "WarningMsg" },
              "─",
              "╮",
              "│",
              "╯",
              "─",
              "╰",
              "│",
            },
            winhighlight = "Normal:Pmenu,CursorLine:PmenuSel,Search:None",
          },
          documentation = {
            auto_show = true,
            window = {
              border = {
                { "󰙎", "WarningMsg" },
                "─",
                "╮",
                "│",
                "╯",
                "─",
                "╰",
                "│",
              },
              winhighlight = "Normal:Pmenu,CursorLine:PmenuSel,Search:None",
            },
          },
          ghost_text = { enabled = false },
          accept = {
            auto_brackets = {
              enabled = true,
              semantic_token_resolution = { enabled = true },
            },
          },
        },
        sources = {
          default = {
            "avante",
            "lsp",
            "path",
            "snippets",
            "buffer",
          },
          providers = {
            avante = {
              module = "blink-cmp-avante",
              name = "Avante",
            },
          },
        },
      })
    end,
  },
}
