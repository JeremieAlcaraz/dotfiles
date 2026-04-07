-- Grapple : bookmarks fichiers (utilisé par tabby + incline)
return {
  {
    "cbochs/grapple.nvim",
    event = "VeryLazy",
    opts = {
      scope = "git",
    },
    keys = {
      { "<leader>ga", "<cmd>GrappleTag<cr>",    desc = "Grapple: tag file" },
      { "<leader>gd", "<cmd>GrappleUntag<cr>",  desc = "Grapple: untag file" },
      { "<leader>gg", "<cmd>GrappleToggle<cr>", desc = "Grapple: toggle tags" },
      { "<leader>1",  "<cmd>GrappleSelect index=1<cr>", desc = "Grapple: file 1" },
      { "<leader>2",  "<cmd>GrappleSelect index=2<cr>", desc = "Grapple: file 2" },
      { "<leader>3",  "<cmd>GrappleSelect index=3<cr>", desc = "Grapple: file 3" },
      { "<leader>4",  "<cmd>GrappleSelect index=4<cr>", desc = "Grapple: file 4" },
    },
  },
}
