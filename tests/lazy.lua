-- Run each filetype in a fresh editor so it is the first loading trigger.
vim.opt.runtimepath:prepend(arg[1])
local spec = dofile("examples/lazyvim.lua")
spec[1].dir = vim.fn.getcwd()
require("lazy").setup(spec, {
  install = { missing = false },
  change_detection = { enabled = false },
  -- Keep Neovim's bundled Lua parser on the runtime path.
  performance = { rtp = { reset = false } },
  pkg = { enabled = false },
  rocks = { enabled = false },
})

local function unloaded()
  assert(not package.loaded.edgejs, "Edge module loaded early")
  assert(not vim.list_contains(vim.api.nvim_list_runtime_paths(), spec[1].dir), "Edge plugin loaded early")
end

unloaded()
vim.cmd.edit("examples/lazyvim.lua")
unloaded()
vim.cmd.edit(arg[2])
assert(vim.bo.filetype == "html")
unloaded()

vim.cmd.edit(arg[3])
assert(vim.bo.filetype == arg[4], "first filetype")
assert(vim.fn.maparg("gf", "n") ~= "", "first buffer mapping")
local function client()
  local clients = vim.lsp.get_clients({ name = "edgejs", bufnr = 0 })
  assert(#clients == 1, "expected one Edge client")
  return clients[1].id
end

local id = client()
if vim.bo.filetype ~= "edge" then
  vim.cmd("normal gf")
end
assert(vim.bo.filetype == "edge" and vim.bo.syntax == "edge", "template syntax")
assert(vim.bo.indentexpr:find("edgejs.blocks", 1, true), "template indentation")
assert(vim.bo.commentstring == "{{-- %s --}}", "template ftplugin")
assert(client() == id, "reuse Edge client")
