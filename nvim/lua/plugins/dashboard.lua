local file_utils = require("utils.files")
return {
  {
    "folke/snacks.nvim",
    opts = {
      dashboard = {
        autokeys = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890",
        preset = {
          header = [[
          

          (`-')  _   (`-')  (`-')  _<-. (`-')    _      (`-')  _ 
          ( OO).-/<-.(OO )  ( OO).-/   \(OO )_  (_)     ( OO).-/ 
   <-.--.(,------.,------,)(,------.,--./  ,-.) ,-(`-')(,------. 
 (`-'| ,| |  .---'|   /`. ' |  .---'|   `.'   | | ( OO) |  .---' 
 (OO |(_|(|  '--. |  |_.' |(|  '--. |  |'.'|  | |  |  )(|  '--.  
,--. |  | |  .--' |  .   .' |  .--' |  |   |  |(|  |_/  |  .--'  
|  '-'  / |  `---.|  |\  \  |  `---.|  |   |  | |  |'-> |  `---. 
 `-----'  `------'`--' '--' `------'`--'   `--' `--'    `------']],
        },
        formats = {
          file = file_utils.format_file_for_dashboard,
        },
        sections = {
          { section = "header", gap = 0, padding = 0 },
          { icon = " ", title = "Keymaps", section = "keys", indent = 2, padding = 1, gap = 0 },
          { icon = " ", title = "Recent Files", section = "recent_files", indent = 2, padding = 1 },
          { icon = " ", title = "Projects", section = "projects", indent = 2, padding = 1 },
          { section = "startup" },
        },
      },
      picker = {
        sources = {
          explorer = {
            exclude = { "**/_*" },
            actions = {
              annotate_document = function(picker, item)
                local file = item and item.file
                if not file or item.dir then
                  return require("snacks.explorer.actions").actions.explorer_open(picker, item)
                end

                local ext = vim.fn.fnamemodify(file, ":e"):lower()
                if not vim.tbl_contains({ "md", "mdx", "txt", "html", "htm" }, ext) then
                  return require("snacks.explorer.actions").actions.explorer_open(picker, item)
                end
                if vim.fn.executable("plannotator") ~= 1 then
                  return Snacks.notify.error("Plannotator est introuvable dans le PATH")
                end

                file = vim.fn.fnamemodify(file, ":p")
                vim.system({ "plannotator", "annotate", file }, { cwd = picker:cwd(), text = true }, function(result)
                  if result.code ~= 0 then
                    vim.schedule(function()
                      Snacks.notify.error("Plannotator : " .. (result.stderr or "échec du lancement"))
                    end)
                  end
                end)
              end,
              toggle_underscore = function(picker)
                local pattern = "**/_*"
                picker.opts.exclude = picker.opts.exclude or {}

                local index = nil
                for i, glob in ipairs(picker.opts.exclude) do
                  if glob == pattern then
                    index = i
                    break
                  end
                end

                if index then
                  table.remove(picker.opts.exclude, index)
                  Snacks.notify.info("Explorer: fichiers '_' visibles")
                else
                  table.insert(picker.opts.exclude, pattern)
                  Snacks.notify.info("Explorer: fichiers '_' masques")
                end

                picker.list:set_target()
                picker:find()
              end,
            },
            win = {
              list = {
                keys = {
                  ["_"] = "toggle_underscore",
                  ["o"] = { "annotate_document", desc = "Ouvrir dans Plannotator" },
                },
              },
            },
          },
        },
      },
    },
  },
}
