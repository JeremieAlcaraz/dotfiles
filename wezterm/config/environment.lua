local M = {}

local function join_non_empty(parts, sep)
  local out = {}
  for _, p in ipairs(parts) do
    if p and p ~= "" then
      table.insert(out, p)
    end
  end
  return table.concat(out, sep)
end

function M.apply(config)
  -- Déclare le bon TERM pour profiter des capacités natives WezTerm
  -- (ex: strikethrough correctement reconnu par Neovim via terminfo)
  config.term = "wezterm"

  local home = os.getenv("HOME") or ""
  local terminfo_dirs = join_non_empty({
    home ~= "" and (home .. "/.terminfo") or nil,
    "/opt/homebrew/opt/ncurses/share/terminfo",
    os.getenv("TERMINFO_DIRS"),
  }, ":")

  -- Variables d'env injectées au process shell dès le lancement WezTerm
  config.set_environment_variables = {
    PATH = "/opt/homebrew/bin:" .. (os.getenv("PATH") or ""),
    TERMINFO_DIRS = terminfo_dirs,
  }
end

return M