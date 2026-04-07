-- snacks.nvim — override du picker uniquement
-- Layout inspiré de nyanvim : 3 zones (input + list + preview)
return {
  {
    "folke/snacks.nvim",
    opts = {
      picker = {
        layouts = {
          custom = {
            layout = {
              backdrop = false,
              box = "horizontal",
              width = 0.8,
              min_width = 120,
              height = 0.8,
              border = "none",
              {
                box = "vertical",
                border = "none",
                {
                  win = "input",
                  height = 1,
                  border = "rounded",
                  title = "{title} {live} {flags}",
                  title_pos = "center",
                },
                {
                  win = "list",
                  title = "Results",
                  border = "rounded",
                  title_pos = "center",
                },
              },
              {
                win = "preview",
                title = "{preview:Preview}",
                border = "rounded",
                width = 0.5,
                title_pos = "center",
              },
            },
          },
          dropdown_custom = {
            layout = {
              backdrop = false,
              row = 1,
              width = 0.4,
              min_width = 80,
              height = 0.8,
              border = "none",
              box = "vertical",
              {
                win = "preview",
                title = "{preview}",
                height = 0.4,
                border = "rounded",
              },
              {
                box = "vertical",
                border = "none",
                title_pos = "center",
                {
                  win = "input",
                  height = 1,
                  border = "rounded",
                  title_pos = "center",
                  title = "{title} {live} {flags}",
                },
                {
                  win = "list",
                  border = "rounded",
                  title_pos = "center",
                  title = "Results",
                },
              },
            },
          },
          vertical_custom = {
            layout = {
              backdrop = false,
              width = 0.5,
              min_width = 80,
              height = 0.8,
              min_height = 30,
              box = "vertical",
              border = "none",
              {
                win = "input",
                height = 1,
                border = "rounded",
                title = "{title} {live} {flags}",
                title_pos = "center",
              },
              {
                win = "list",
                border = "rounded",
                title = "Results",
                title_pos = "center",
              },
              {
                win = "preview",
                title = "{preview}",
                height = 0.4,
                border = "rounded",
                title_pos = "center",
              },
            },
          },
          vscode_custom = {
            layout = {
              backdrop = false,
              row = 1,
              width = 0.4,
              min_width = 80,
              height = 0.4,
              border = "none",
              box = "vertical",
              {
                win = "input",
                height = 1,
                border = "rounded",
                title = "{title} {live} {flags}",
                title_pos = "center",
              },
              {
                win = "list",
                border = "rounded",
                title = "Results",
                title_pos = "center",
              },
              {
                win = "preview",
                title = "{preview}",
                border = "rounded",
                title_pos = "center",
              },
            },
          },
        },
        sources = {
          files        = { layout = { preset = "custom" } },
          git_files    = { layout = { preset = "custom" } },
          buffers      = { layout = { preset = "dropdown_custom" } },
          projects     = { layout = { preset = "vscode_custom" } },
          grep         = { layout = { preset = "vertical_custom" } },
          grep_buffers = { layout = { preset = "vertical_custom" } },
          todo_comments= { layout = { preset = "vertical_custom" } },
          git_log      = { layout = { preset = "custom" } },
          git_log_file = { layout = { preset = "custom" } },
          help         = { layout = { preset = "custom" } },
          lsp_symbols  = { layout = { preset = "custom" } },
          diagnostics  = { layout = { preset = "vertical_custom" } },
        },
      },
    },
  },
}
