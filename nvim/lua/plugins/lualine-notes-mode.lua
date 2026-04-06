return {
  "nvim-lualine/lualine.nvim",
  opts = function(_, opts)
    table.insert(opts.sections.lualine_x, 1, {
      function()
        return vim.b.notes_mode and "󱞁 NOTES" or ""
      end,
      color = function()
        if vim.b.notes_mode then
          return { fg = "#1e1e2e", bg = "#f9e2af", gui = "bold" }
        end
      end,
    })
  end,
}
