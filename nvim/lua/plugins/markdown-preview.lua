-- Override des keymaps de markdown-preview.nvim pour libérer <leader>cp.
return {
  {
    "iamcco/markdown-preview.nvim",
    keys = function(_, keys)
      -- Retire le mapping LazyVim par défaut sur <leader>cp.
      keys = vim.tbl_filter(function(key)
        return key[1] ~= "<leader>cp"
      end, keys)

      -- Réassigne Markdown Preview sur <leader>cP (P majuscule).
      vim.list_extend(keys, {
        { "<leader>cP", "<cmd>MarkdownPreviewToggle<cr>", ft = "markdown", desc = "Markdown Preview" },
      })

      return keys
    end,
  },
}
