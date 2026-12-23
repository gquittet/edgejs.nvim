local group = vim.api.nvim_create_augroup("edgejs", { clear = true })
vim.api.nvim_create_autocmd({ "BufWritePost", "BufFilePost", "BufDelete" }, {
  group = group,
  pattern = "*.edge",
  callback = function()
    require("edgejs").refresh()
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = group,
  callback = function(event)
    if vim.tbl_contains({ "edge", "javascript", "typescript" }, event.match) or vim.b[event.buf].edgejs_client then
      require("edgejs").attach(event.buf)
    end
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = group,
  pattern = { "javascript", "typescript" },
  callback = function(event)
    if vim.fn.maparg("gf", "n") ~= "" then
      return
    end
    vim.keymap.set("n", "gf", require("edgejs").jump, { buffer = event.buf, desc = "Open Edge view or file" })
    vim.b.undo_ftplugin = (vim.b.undo_ftplugin or "") .. " | silent! nunmap <buffer> gf"
  end,
})

vim.api.nvim_create_user_command("EdgeInstall", function()
  require("edgejs.install")()
end, { desc = "Install the Edge Tree-sitter parser" })
