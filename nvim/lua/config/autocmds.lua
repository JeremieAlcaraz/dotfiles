-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- Désactiver le spell checker de LazyVim pour markdown et text
vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- Auto-indentation pour les fichiers HJSON à la sauvegarde
vim.api.nvim_create_autocmd("BufWritePre", {
  pattern = { "*.hjson" },
  callback = function()
    local view = vim.fn.winsaveview() -- Sauvegarde la position du curseur
    vim.cmd("normal! gg=G") -- Sélectionne tout et indente (=)
    vim.fn.winrestview(view) -- Restaure la position du curseur
  end,
})

local pkm_repo = "~/Development/_programmation/tries/2026-03-07-pkm"
local pkm_entities_prefix = pkm_repo .. "/pkm/entities/"

vim.api.nvim_create_autocmd("BufWritePost", {
  pattern = "*.md",
  callback = function(args)
    local file = vim.fn.fnamemodify(args.file, ":p")
    if not vim.startswith(file, pkm_entities_prefix) then
      return
    end

    local result = vim.system({
      "just",
      "sync-frontmatter",
      file,
    }, { cwd = pkm_repo, text = true }):wait()

    if result.code ~= 0 then
      local err = (result.stderr and result.stderr ~= "") and result.stderr or result.stdout or "sync-frontmatter failed"
      vim.schedule(function()
        vim.notify(err, vim.log.levels.ERROR)
      end)
      return
    end

    if vim.api.nvim_buf_is_valid(args.buf) and not vim.bo[args.buf].modified then
      local view = vim.fn.winsaveview()
      vim.api.nvim_buf_call(args.buf, function()
        vim.cmd("silent! checktime")
      end)
      vim.fn.winrestview(view)
    end
  end,
})
