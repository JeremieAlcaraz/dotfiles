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

-- Dans les block scalars YAML (`|`, `|-`, `>`...), Treesitter voit tout le bloc
-- comme une string. On surligne donc nous-mêmes les lignes qui commencent par `#`
-- pour garder le même gris clair que les vrais commentaires YAML.
local yaml_block_comment_ns = vim.api.nvim_create_namespace("jerem_yaml_block_scalar_comments")

local function yaml_indent(line)
  return #(line:match("^%s*") or "")
end

local function is_yaml_block_scalar_header(line)
  local trimmed = vim.trim(line)
  if trimmed == "" or vim.startswith(trimmed, "#") then
    return false
  end

  local without_trailing_comment = line:gsub("%s+#.*$", "")
  return without_trailing_comment:match("[|>][%+%-]*%d*%s*$") ~= nil
end

local function highlight_yaml_block_scalar_comments(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].filetype ~= "yaml" then
    return
  end

  vim.api.nvim_buf_clear_namespace(bufnr, yaml_block_comment_ns, 0, -1)

  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local block_header_indent = nil

  for lnum, line in ipairs(lines) do
    local trimmed = vim.trim(line)
    local indent = yaml_indent(line)

    if block_header_indent then
      if trimmed ~= "" and indent <= block_header_indent then
        block_header_indent = nil
      elseif trimmed ~= "" then
        local first_non_ws = line:find("%S")
        if first_non_ws and line:sub(first_non_ws, first_non_ws) == "#" then
          vim.api.nvim_buf_set_extmark(bufnr, yaml_block_comment_ns, lnum - 1, first_non_ws - 1, {
            end_col = #line,
            hl_group = "Comment",
            priority = 200,
          })
        end
      end
    end

    if not block_header_indent and is_yaml_block_scalar_header(line) then
      block_header_indent = indent
    end
  end
end

local yaml_block_comment_group = vim.api.nvim_create_augroup("jerem_yaml_block_scalar_comments", { clear = true })

vim.api.nvim_create_autocmd({ "BufEnter", "TextChanged", "TextChangedI", "BufWritePost" }, {
  group = yaml_block_comment_group,
  pattern = { "*.yaml", "*.yml" },
  callback = function(args)
    highlight_yaml_block_scalar_comments(args.buf)
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = yaml_block_comment_group,
  pattern = "yaml",
  callback = function(args)
    highlight_yaml_block_scalar_comments(args.buf)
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
      "python3", pkm_sync_script, file,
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
