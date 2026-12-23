-- Run from the repository root with nvim --clean -n --headless -l tests/run.lua
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.opt.showmode = false
vim.cmd("filetype off")
vim.cmd("filetype plugin indent on")
vim.cmd("syntax enable")
vim.cmd("runtime plugin/edgejs.lua")

local h = require("tests.helpers")
local tmp = vim.fn.tempname()

local function report(message)
  io.stdout:write(message, "\n")
  io.stdout:flush()
end

local function run(name)
  h.tmp = tmp .. "/" .. name
  vim.cmd("enew!")
  return dofile("tests/" .. name .. ".lua")
end

local function test()
  if vim.env.EDGEJS_TEST_MODULE then
    run("diagnostics")
    report("✓ EdgeJS diagnostics")
  else
    report("- Diagnostics skipped (EDGEJS_TEST_MODULE not set)")
  end
  run("install")
  report("✓ EdgeInstall")
  run("filetype")
  report("✓ Filetype detection")
  run("syntax")
  report("✓ Syntax highlighting")
  local treesitter = run("treesitter")
  report(treesitter and "✓ Tree-sitter highlighting" or "- Tree-sitter skipped (Edge parser not installed)")
  run("editing")
  report("✓ Indentation and folding")
  run("native")
  report("✓ Native completion")
  local lazyTested = run("loading")
  report(lazyTested and "✓ Lazy loading" or "- Lazy loading skipped (lazy.nvim not installed)")
  run("adonis")
  report("✓ AdonisJS detection")
  run("completion")
  run("navigation")
  report("✓ View navigation")
  run("lsp")
  report("✓ LSP integration")
  return treesitter and lazyTested and vim.env.EDGEJS_TEST_MODULE ~= nil
end

local ok, result = xpcall(test, debug.traceback)
vim.fn.delete(tmp, "rf")
assert(ok, result)
report(result and "\nAll tests passed." or "\nAll enabled tests passed. See skipped tests above.")
