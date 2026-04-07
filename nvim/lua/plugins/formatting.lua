-- Override conform.nvim : désactiver prettier sur markdown
-- prettier reformatte le markdown au :w ce qui casse le layout
return {
  {
    "stevearc/conform.nvim",
    opts = {
      formatters_by_ft = {
        markdown = {},     -- désactive prettier sur markdown
        ["markdown.mdx"] = {},
      },
    },
  },
}
