return {
  "jakewvincent/mkdnflow.nvim",
  ft = { "markdown" },
  opts = {
    mappings = {
      MkdnFollowLink = false,
      MkdnEnter = false,
      MkdnTableAlignLeft = false,
      MkdnTableAlignRight = false,
      MkdnTableAlignCenter = false,
      MkdnTableAlignDefault = false,
    },
  },
  keys = {
    { "gf", "<Cmd>MkdnFollowLink<CR>", ft = "markdown", desc = "Follow markdown link" },
    { "<BS>", "<Cmd>MkdnGoBack<CR>", ft = "markdown", desc = "Go back (previous file)" },
  },
}
