return {
  {
    "zbirenbaum/copilot.lua",
    cmd = "Copilot",
    event = "InsertEnter",
    opts = {
      suggestion = { enabled = false },
      panel = { enabled = false },
    },
  },
  {
    "yetone/avante.nvim",
    event = "VeryLazy",
    version = false,
    build = "make",
    dependencies = {
      "nvim-lua/plenary.nvim",
      "MunifTanjim/nui.nvim",
      "zbirenbaum/copilot.lua",
      "folke/snacks.nvim",
    },
    keys = {
      { "<leader>acc", "<cmd>AvanteChat<cr>", desc = "Avante Chat" },
      { "<leader>act", "<cmd>AvanteToggle<cr>", desc = "Avante Toggle" },
      { "<leader>acr", "<cmd>AvanteRefresh<cr>", desc = "Avante Refresh" },
    },
    opts = {
      provider = "copilot-claude-haiku",
      instructions_file = "CLAUDE.md",
      mode = "agentic",
      providers = {
        copilot = { model = "gpt-4o" },
        ["copilot-claude-haiku"] = {
          __inherited_from = "copilot",
          model = "claude-haiku-4.5",
        },
      },
      behavior = {
        auto_suggestions = false,
        enable_claude_text_editor_tool_mode = true,
        enable_cursor_planning_mode = true,
      },
      hints = { enabled = true },
      windows = {
        wrap = true,
        sidebar_header = {
          enabled = true,
          rounded = true,
        },
      },
    },
    config = function(_, opts)
      require("avante").setup(opts)

      vim.api.nvim_set_hl(0, "AvanteSidebarWinSeparator", { fg = "#7aa2f7", bg = "NONE", bold = true })
      vim.api.nvim_set_hl(0, "AvanteSidebarWinHorizontalSeparator", { fg = "#7aa2f7", bg = "NONE", bold = true })
      vim.opt.fillchars:append("vert:│")
    end,
  },
}
