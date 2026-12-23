-- Optional LazyVim spec for an existing emmet-language-server installation.
return {
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      local servers = opts.servers or {}
      opts.servers = servers
      local name = "emmet_language_server"
      local config = servers[name] or {}
      servers[name] = config
      config.filetypes = vim.deepcopy(config.filetypes or vim.lsp.config[name].filetypes)
      if not vim.tbl_contains(config.filetypes, "edge") then
        table.insert(config.filetypes, "edge")
      end
      config.init_options = vim.tbl_deep_extend("force", config.init_options or {}, {
        includeLanguages = { edge = "html" },
      })
    end,
  },
}
