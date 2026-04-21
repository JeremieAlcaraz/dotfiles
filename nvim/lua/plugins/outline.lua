return {
  {
    "hedyhli/outline.nvim",
    cmd = { "Outline", "OutlineOpen", "OutlineClose", "OutlineStatus" },
    keys = {
      { "<leader>no", "<cmd>Outline<CR>", desc = "Notes Outline" },
    },
    opts = {
      providers = {
        -- For markdown notes, use a local headings-only provider first
        priority = { "markdown_headings", "markdown", "lsp", "coc", "norg", "man" },
        markdown = {
          filetypes = { "markdown", "md", "mdx", "quarto", "rmd" },
        },
        lsp = {
          -- Also prevent markdown LSP clients from being picked by Outline
          blacklist_clients = {
            marksman = true,
            markdown_oxide = true,
            ltex = true,
            vale_ls = true,
          },
        },
      },
    },
  },
}
