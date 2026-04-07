return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = false,
    priority = 1000,
    opts = {
      flavour = "mocha",
      transparent_background = false,
      term_colors = false,
      dim_inactive = {
        enabled = false,
        shade = "dark",
        percentage = 0.15,
      },
      background = {
        dark = "mocha",
        light = "latte",
      },
      styles = {
        keywords = { "italic" },
        types = { "bold" },
        conditionals = { "italic" },
        loops = { "italic" },
        comments = { "italic" },
        functions = { "bold" },
      },
      custom_highlights = function(colors)
        local darken = require("catppuccin.utils.colors").darken
        return {
          ["@variable.builtin"] = { italic = true },
          Pmenu = { bg = colors.base },
          Float = { bg = colors.base },
          FloatBorder = { bg = colors.base },
          NormalFloat = { bg = colors.base },
          FloatTitle = { fg = colors.crust, bg = colors.blue, bold = true, italic = true },
          TreesitterContext = { bg = colors.base, blend = 0 },
          TreesitterContextLineNumber = { bg = colors.mantle },
          TreesitterContextBottom = { style = {} },
          TreesitterContextLineNumberBottom = { style = {} },
          Folded = { bg = colors.base },
          CopilotSuggestion = { fg = darken(colors.teal, 0.5), italic = true },
          IlluminatedWordText = { bg = colors.surface0, underline = true },
          IlluminatedWordRead = { bg = colors.surface0, underline = true },
          IlluminatedWordWrite = { bg = colors.surface0, underline = true, standout = true },
          NoiceCmdlinePopup = { bg = colors.base, blend = 0 },
          NoicePopup = { bg = colors.base, blend = 0 },
          SnacksPickerTitle = { fg = colors.crust, bg = colors.mauve, bold = true, italic = true },
          SnacksPickerListTitle = { fg = colors.crust, bg = colors.green, bold = true, italic = true },
          SnacksPickerInputTitle = { fg = colors.crust, bg = colors.red, bold = true, italic = true },
          SnacksPickerInputSearch = { fg = colors.crust, bg = colors.blue, bold = true, italic = true },
          ["@comment.note"] = { link = "Comment" },
          ["@comment.todo"] = { link = "Comment" },
          ["@comment.hint"] = { link = "Comment" },
          ["@comment.info"] = { link = "Comment" },
          ["@comment.error"] = { link = "Comment" },
          ["@comment.warning"] = { link = "Comment" },
        }
      end,
      integrations = {
        aerial = true,
        alpha = true,
        cmp = true,
        dashboard = true,
        flash = true,
        fzf = true,
        grug_far = true,
        gitsigns = true,
        headlines = true,
        illuminate = { enabled = true, lsp = true },
        indent_blankline = { enabled = true, scope_color = "mauve", colored_indent_levels = false },
        leap = true,
        lsp_trouble = true,
        markdown = true,
        mason = true,
        mini = { enabled = true, indentscope_color = "mauve" },
        native_lsp = { enabled = true, inlay_hints = { background = true } },
        navic = { enabled = true, custom_bg = "lualine" },
        neotest = true,
        neotree = true,
        noice = true,
        notify = true,
        rainbow_delimiters = true,
        render_markdown = true,
        semantic_tokens = true,
        snacks = { enabled = true },
        telescope = { enabled = true },
        treesitter = true,
        treesitter_context = true,
        which_key = true,
      },
    },
    specs = {
      {
        "akinsho/bufferline.nvim",
        optional = true,
        opts = function(_, opts)
          if (vim.g.colors_name or ""):find("catppuccin") then
            opts.highlights = require("catppuccin.special.bufferline").get_theme()
          end
        end,
      },
    },
  },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "catppuccin",
    },
  },
  -- Theme toggle keymap (<leader>ut)
  {
    "folke/which-key.nvim",
    optional = true,
    opts = {
      spec = {
        {
          "<leader>ut",
          function()
            require("utils.theme").toggle()
          end,
          desc = "Toggle Theme",
          icon = { icon = "🎨", color = "yellow" },
        },
      },
    },
  },
  -- Register :ThemeToggle command
  {
    "LazyVim/LazyVim",
    opts = function()
      require("utils.theme").register_command()
    end,
  },
}
