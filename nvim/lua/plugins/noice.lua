return {
  {
    "rcarriga/nvim-notify",
    lazy = false,
    opts = {
      level = "info",
      background_color = "#191724",
    },
  },
  {
    "folke/noice.nvim",
    event = "VeryLazy",
    opts = {
      lsp = {
        progress = { enabled = true },
        hover = { enabled = true },
        signature = { enabled = true },
      },
      presets = {
        bottom_search = false,
        command_palette = true,
        long_message_to_split = false,
        lsp_doc_border = true,
        inc_rename = true,
      },
      notify = { enabled = true },
      messages = { enabled = true },
      popupmenu = {
        enabled = false,
      },
    },
  },
}
