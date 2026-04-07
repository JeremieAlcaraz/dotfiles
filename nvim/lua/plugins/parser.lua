-- Extension de la config nvim-treesitter de LazyVim
-- On override juste ensure_installed, LazyVim gère le reste
return {
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = {
        "bash", "c", "cmake", "comment", "cpp", "css", "dart",
        "diff", "dockerfile", "fish", "git_rebase", "gitattributes",
        "gitcommit", "gitignore", "go", "gomod", "gosum", "gowork",
        "graphql", "html", "ini", "java", "javascript", "json",
        "json5", "jsonc", "kdl", "lua", "luap", "make", "markdown",
        "markdown_inline", "nix", "php", "pug", "python", "regex",
        "ruby", "ron", "rust", "scss", "smali", "sql", "svelte",
        "swift", "toml", "tsx", "typescript", "vim", "vue", "yaml", "zig",
      },
    },
  },
}
