return {
  {
    dir = "~/Development/_programmation/tries/2026-03-11-backlink-nvim",
    keys = {
      { "<leader>nb", "<cmd>BacklinkInsert<cr>", desc = "Insert Backlink" },
      { "<leader>nl", "<cmd>BacklinkList<cr>", desc = "List Backlinks" },
      { "<leader>ns", "<cmd>BacklinkSync<cr>", desc = "Sync Backlinks" },
    },
    config = function()
      require("backlink").setup({
        vault_path = "~/Development/_programmation/tries/2026-03-11-backlink-nvim/mini-vault",
      })
    end,
  },
  {
    "folke/which-key.nvim",
    opts = {
      spec = {
        { "<leader>n", group = "notes", icon = { icon = "󱞁", color = "blue" } },
      },
    },
  },
}
