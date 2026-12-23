local h = require("tests.helpers")
local eq, fixture = h.eq, h.fixture
local edge = require("edgejs")
local ns = vim.api.nvim_create_namespace("edgejs")
local options = { diagnostics = { enabled = true }, completion = { enabled = false } }

local function workers()
  local jobs = {}
  for _, chan in ipairs(vim.api.nvim_list_chans()) do
    if chan.argv and (chan.argv[2] or ""):match("edgejs%-diagnostics%.mjs$") then
      table.insert(jobs, chan.id)
    end
  end
  return jobs
end

local function waitFor(label, condition)
  assert(vim.wait(5000, condition, 10), label)
end

local function errors(buf)
  return vim.diagnostic.get(buf, { namespace = ns })
end

local function errorAt(buf, code)
  waitFor(code, function()
    local items = errors(buf)
    return #items == 1 and items[1].code == code
  end)
  return errors(buf)[1]
end

-- Both projects resolve the same hoisted package but have separate workers.
vim.fn.mkdir(h.tmp .. "/node_modules", "p")
assert(
  vim.uv.fs_symlink(
    vim.fn.fnamemodify(vim.env.EDGEJS_TEST_MODULE, ":p"),
    h.tmp .. "/node_modules/edge.js",
    { dir = true, junction = false }
  )
)
fixture("app/package.json", { "{}" })
fixture("other/package.json", { "{}" })
local first = fixture("app/first.edge", { "@if(user)" })
vim.cmd.edit(first)
local buf = vim.api.nvim_get_current_buf()
eq(nil, package.loaded["edgejs.diagnostics"], "diagnostics module not loaded by default")
eq({}, workers(), "diagnostics off by default")
edge.setup(options)
local item = errorAt(buf, "E_UNCLOSED_TAG")
eq("Unclosed tag if", item.message, "compiler message")
eq(vim.diagnostic.severity.ERROR, item.severity, "compiler severity")
eq("edge.js", item.source, "compiler source")
local job = assert(workers()[1])

vim.cmd.edit(fixture("app/second.edge", { "line", "<p>é😀 {{ user. }}</p>" }))
local second = vim.api.nvim_get_current_buf()
item = errorAt(second, "E_ACORN_ERROR")
eq(1, item.lnum, "zero-based row")
eq(#"<p>é😀 {{ user. ", item.col, "UTF-16 to byte offset")
eq({ job }, workers(), "reuse daemon within project")
eq({}, vim.lsp.get_clients({ name = "edgejs", bufnr = second }), "diagnostics without completion")

local function change(text)
  vim.api.nvim_buf_set_lines(second, 0, -1, false, vim.split(text, "\n"))
  vim.api.nvim_exec_autocmds("TextChangedI", { buffer = second })
end

change("{{-- open")
vim.wait(220)
change("@if(")
vim.wait(220)
eq("E_ACORN_ERROR", errors(second)[1].code, "restart debounce after typing")
errorAt(second, "E_UNCLOSED_PAREN")
change("@each(foo)\n@end")
vim.cmd("silent write")
errorAt(second, "E_UNALLOWED_EXPRESSION")
change("{{ user.name }}")
waitFor("clear after correction", function()
  return #errors(second) == 0
end)

-- Queue an error, then edit before Neovim can consume its response.
change("@if(user)")
vim.api.nvim_exec_autocmds("BufWritePost", { buffer = second })
vim.schedule(function()
  change("{{ user.name }}")
  -- A second request on the same worker acts as a barrier.
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "@if(" })
  vim.api.nvim_exec_autocmds("BufWritePost", { buffer = buf })
end)
errorAt(buf, "E_UNCLOSED_PAREN")
eq({}, errors(second), "discard results for older text")
change("@can('edit')\n@else\n@end")
vim.cmd("silent write")
vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "{{" })
vim.api.nvim_exec_autocmds("BufWritePost", { buffer = buf })
errorAt(buf, "E_UNCLOSED_CURLY_BRACE")
eq({}, errors(second), "skip errors without locations")
vim.fn.jobstop(job)
waitFor("worker stopped", function()
  return #workers() == 0
end)
change("{{-- open")
vim.cmd("silent write")
errorAt(second, "E_UNCLOSED_CURLY_BRACE")
assert(workers()[1] ~= job, "restart after interruption")

vim.cmd.edit(fixture("other/page.edge", { "@if(user)" }))
errorAt(0, "E_UNCLOSED_TAG")
eq(2, #workers(), "one daemon per project")
vim.api.nvim_buf_delete(buf, { force = true })
eq(2, #workers(), "keep worker while another buffer uses it")
vim.api.nvim_buf_delete(second, { force = true })
waitFor("last buffer releases worker", function()
  return #workers() == 1
end)
vim.bo.filetype = "html"
eq({}, errors(0), "clear when filetype changes")
waitFor("release on filetype change", function()
  return #workers() == 0
end)
vim.bo.filetype = "edge"
errorAt(0, "E_UNCLOSED_TAG")
edge.setup({})
eq({}, errors(0), "clear on disable")
waitFor("disable stops workers", function()
  return #workers() == 0
end)

-- Missing Node must not prevent use of the other editing features.
local notify, path = vim.notify, vim.env.PATH
local warnings = {}
local function captureWarning(message, level)
  table.insert(warnings, { message, level })
end
vim.notify = captureWarning
vim.env.PATH = h.tmp
edge.setup({ diagnostics = { enabled = true } })
vim.wait(1000, function()
  return #warnings > 0
end)
vim.cmd.edit(fixture("other/another.edge"))
vim.wait(50)
vim.env.PATH, vim.notify = path, notify
edge.setup({})
eq(1, #warnings, "one missing Node warning per project")
eq(vim.log.levels.WARN, warnings[1][2], "missing Node warning level")
eq({}, workers(), "no job without Node")
eq("@debugger", h.complete("@deb")["@debugger"], "completion still works without Node")
