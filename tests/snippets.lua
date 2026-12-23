-- Run in the native test editor to isolate deferred snippet choice menus.
local snippets = require("edgejs.snippets")
vim.snippet.stop()
vim.cmd("enew!")
for _, group in pairs(snippets) do
  for label, body in pairs(group) do
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "" })
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    local ok, err = pcall(vim.snippet.expand, body)
    assert(ok, label .. ": " .. tostring(err))
    vim.snippet.stop()
  end
end
