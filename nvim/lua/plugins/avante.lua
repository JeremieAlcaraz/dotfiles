return {
  {
    "zbirenbaum/copilot.lua",
    cmd = "Copilot",
    event = "InsertEnter",
    opts = {
      suggestion = { enabled = true, auto_trigger = true },
      panel = { enabled = false },
    },
  },
  {
    "yetone/avante.nvim",
    cmd = { "AvanteChat", "AvanteToggle", "AvanteRefresh" },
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
      provider = "codex",
      auto_suggestions_provider = "copilot",
      instructions_file = "CLAUDE.md",
      mode = "agentic",
      acp_providers = {
        ["pi"] = {
          command = "~/dotfiles/scripts/pi-acp-wrapper.sh",
          args = {},
          env = {
            NODE_NO_WARNINGS = "1",
          },
        },
        ["codex"] = {
          command = "npm",
          args = { "exec", "--yes", "@zed-industries/codex-acp", "--" },
          env = {
            NODE_NO_WARNINGS = "1",
            OPENAI_API_KEY = os.getenv("OPENAI_API_KEY"),
          },
        },
      },
      providers = {
        copilot = { model = "gpt-4o" },
        ["copilot-claude-haiku"] = {
          __inherited_from = "copilot",
          model = "claude-haiku-4.5",
        },
      },
      behaviour = {
        auto_suggestions = false,
        auto_suggestions_respect_ignore = false,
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

      -- When main provider is ACP (pi/codex), avante skips provider setup.
      -- Force setup for the auto-suggestions provider so ghost suggestions can authenticate/work.
      pcall(function()
        local Providers = require("avante.providers")
        local p = Providers[opts.auto_suggestions_provider]
        if p then Providers.env.setup({ provider = p }) end
      end)

      vim.api.nvim_set_hl(0, "AvanteSidebarWinSeparator", { fg = "#7aa2f7", bg = "NONE", bold = true })
      vim.api.nvim_set_hl(0, "AvanteSidebarWinHorizontalSeparator", { fg = "#7aa2f7", bg = "NONE", bold = true })
      vim.opt.fillchars:append("vert:│")
    end,
  },
}
