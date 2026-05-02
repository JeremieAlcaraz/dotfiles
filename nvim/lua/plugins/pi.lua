return {
  {
    "pablopunk/pi.nvim",
    opts = {
      provider = "openai-codex",
      model = "gpt-5.3-codex",
      max_context_lines = 300,
      max_context_bytes = 24000,
      selection_context_lines = 40,
      skills = true,
      extensions = true,
      tools = true,
    },
    keys = {
      { "<leader>ap", "<cmd>PiAsk<CR>", desc = "Pi Ask" },
      { "<leader>ap", "<cmd>PiAskSelection<CR>", mode = "v", desc = "Pi Ask Selection" },
      { "<leader>aP", "<cmd>PiCancel<CR>", desc = "Pi Cancel" },
      { "<leader>al", "<cmd>PiLog<CR>", desc = "Pi Log" },
    },
  },
}
