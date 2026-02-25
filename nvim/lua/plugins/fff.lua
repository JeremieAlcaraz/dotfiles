return {
  "dmtrKovalenko/fff.nvim",
  build = function()
    require("fff.download").download_or_build_binary()
  end,
  opts = {
    debug = {
      enabled = true,
      show_scores = true,
    },
  },
  lazy = false,
  keys = {
    {
      "<leader>fC",
      function()
        require("fff").find_files()
      end,
      desc = "FFF files (cwd)",
    },
    {
      "<leader>fG",
      function()
        local ok, fff = pcall(require, "fff")
        if not ok then
          vim.notify("fff.nvim not available", vim.log.levels.ERROR)
          return
        end

        local root = vim.fn.systemlist("git rev-parse --show-toplevel")[1]
        if vim.v.shell_error ~= 0 or root == nil or root == "" then
          vim.notify("Not in a git repository", vim.log.levels.WARN)
          return
        end

        if type(fff.find_in_git_root) == "function" then
          fff.find_in_git_root()
          return
        end

        if type(fff.find_files_in_dir) == "function" then
          fff.find_files_in_dir(root)
          return
        end

        fff.find_files()
      end,
      desc = "FFF files (git root)",
    },
    {
      "<leader>fS",
      function()
        require("fff").live_grep()
      end,
      desc = "FFF grep (cwd)",
    },
    {
      "<leader>fP",
      function()
        local parent = vim.fn.fnamemodify(vim.fn.getcwd(), ":h")
        require("fff").live_grep({ cwd = parent })
      end,
      desc = "FFF grep (parent)",
    },
    {
      "<leader>f0",
      function()
        local ok, fff = pcall(require, "fff")
        if not ok then
          vim.notify("fff.nvim not available", vim.log.levels.ERROR)
          return
        end

        local root = vim.fn.systemlist("git rev-parse --show-toplevel")[1]
        if vim.v.shell_error ~= 0 or root == nil or root == "" then
          root = vim.fn.getcwd()
        end

        if type(fff.change_indexing_directory) == "function" then
          fff.change_indexing_directory(root)
        end

        if type(fff.find_files_in_dir) == "function" then
          fff.find_files_in_dir(root)
          return
        end

        fff.find_files()
      end,
      desc = "FFF reset scope (root)",
    },
  },
}
