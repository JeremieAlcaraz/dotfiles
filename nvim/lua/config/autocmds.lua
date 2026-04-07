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

-- Options spécifiques aux fichiers markdown
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "mdx" },
  callback = function()
    vim.opt_local.conceallevel = 2  -- masque les URLs dans [texte](url)
    vim.opt_local.wrap = false       -- nowrap : évite que les tableaux se cassent
  end,
})

local folds_view_group = vim.api.nvim_create_augroup("jerem_fold_views", { clear = true })

local function supports_view(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return false
  end

  if vim.bo[bufnr].buftype ~= "" then
    return false
  end

  local name = vim.api.nvim_buf_get_name(bufnr)
  return name ~= ""
end

local function save_view(bufnr)
  if not supports_view(bufnr) then
    return
  end

  vim.api.nvim_buf_call(bufnr, function()
    vim.cmd("silent! mkview! 1")
  end)
end

local function load_view(bufnr)
  if not supports_view(bufnr) then
    return
  end

  vim.api.nvim_buf_call(bufnr, function()
    vim.cmd("silent! loadview 1")
  end)
end

vim.api.nvim_create_autocmd("BufWinEnter", {
  group = folds_view_group,
  callback = function(args)
    load_view(args.buf)
  end,
})

vim.api.nvim_create_autocmd("BufWinLeave", {
  group = folds_view_group,
  callback = function(args)
    save_view(args.buf)
  end,
})

vim.api.nvim_create_autocmd("BufWritePre", {
  group = folds_view_group,
  callback = function(args)
    save_view(args.buf)
  end,
})

vim.api.nvim_create_autocmd("BufWritePost", {
  group = folds_view_group,
  callback = function(args)
    load_view(args.buf)
    save_view(args.buf)
  end,
})

-- Auto-indentation pour les fichiers HJSON à la sauvegarde
vim.api.nvim_create_autocmd("BufWritePre", {
  pattern = { "*.hjson" },
  callback = function()
    local view = vim.fn.winsaveview() -- Sauvegarde la position du curseur
    vim.cmd("normal! gg=G") -- Sélectionne tout et indente (=)
    vim.fn.winrestview(view) -- Restaure la position du curseur
  end,
})

local pkm_root = "~/code/pkm"
local pkm_sync_script = pkm_root .. "/_tools/scripts/sync_frontmatter.py"

vim.api.nvim_create_autocmd("BufWritePost", {
  pattern = "*.md",
  callback = function(args)
    local file = vim.fn.fnamemodify(args.file, ":p")
    if not vim.startswith(file, pkm_root .. "/") then
      return
    end

    local result = vim.system({
      "uv", "run", "--script", pkm_sync_script, file,
    }, { text = true }):wait()

    if result.code ~= 0 then
      local err = (result.stderr and result.stderr ~= "") and result.stderr or result.stdout or "sync-frontmatter failed"
      vim.schedule(function()
        vim.notify(err, vim.log.levels.ERROR)
      end)
      return
    end

    -- Detect file rename
    local new_path = result.stdout and result.stdout:match("PKM_RENAMED:(.+%.md)")
    if new_path then
      new_path = vim.trim(new_path)
      vim.schedule(function()
        vim.cmd("edit " .. vim.fn.fnameescape(new_path))
        if vim.api.nvim_buf_is_valid(args.buf) then
          vim.api.nvim_buf_delete(args.buf, { force = true })
        end
        vim.notify(
          string.format("PKM: renamed → %s", vim.fn.fnamemodify(new_path, ":t")),
          vim.log.levels.INFO
        )
      end)
      return
    end

    -- No rename: just reload buffer if unmodified
    if vim.api.nvim_buf_is_valid(args.buf) and not vim.bo[args.buf].modified then
      local view = vim.fn.winsaveview()
      vim.api.nvim_buf_call(args.buf, function()
        vim.cmd("silent! checktime")
      end)
      vim.fn.winrestview(view)
    end
  end,
})
