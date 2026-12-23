local h = require("tests.helpers")
local eq, fixture = h.eq, h.fixture
-- Exercise the real insert-mode textlock and snippet expansion in a clean editor.
fixture("native/package.json", { "{}" })
fixture("native/resources/views/partials/header.edge")
local child = vim.fn.jobstart({
  vim.v.progpath,
  "--clean",
  "-n",
  "-i",
  "NONE",
  "--embed",
  "--headless",
  "--cmd",
  "set runtimepath^=.",
  fixture("native/resources/views/home.edge"),
}, { rpc = true })
assert(child > 0, "start native completion test")
local function rpc(method, ...)
  return vim.rpcrequest(child, method, ...)
end
local ok, err = pcall(function()
  rpc("nvim_command", "set completeopt=menuone,noselect")
  local function completeNative(line, left, confirm)
    rpc("nvim_input", "cc" .. line .. ("<Left>"):rep(left) .. "<C-x><C-o>")
    assert(
      vim.wait(2000, function()
        return rpc("nvim_eval", "pumvisible()") == 1
      end, 20),
      "native completion menu for " .. line
    )
    rpc("nvim_input", "<C-n>" .. confirm .. "<Esc>")
    assert(
      vim.wait(2000, function()
        return rpc("nvim_eval", "mode()") == "n"
      end, 20),
      "native completion finished for " .. line
    )
    return rpc("nvim_get_current_line")
  end

  eq("@debugger", completeNative("@deb", 0, "<C-y>"), "native completion acceptance")
  eq("@debugger", completeNative("@debugger", 5, "<C-y>"), "replace directive suffix")
  local view = "@include('partials/header')"
  eq(view, completeNative(view, #"ader')", "<C-y>"), "replace view suffix")
  eq("@debOld", completeNative("@debOld", 3, "<C-e>"), "keep suffix on cancellation")
  eq("@debugger", completeNative("@debOld", 3, "<C-y>"), "replace a different suffix")

  rpc("nvim_input", "cc@if")
  assert(
    vim.wait(2000, function()
      return rpc("nvim_get_current_line") == "@if"
    end, 20),
    "snippet prefix"
  )
  rpc("nvim_exec_lua", "vim.lsp.completion.get()", {})
  assert(
    vim.wait(2000, function()
      return rpc("nvim_eval", "pumvisible()") == 1
    end, 20),
    "manual completion menu"
  )
  rpc("nvim_input", "<C-n><C-y>")
  assert(
    vim.wait(2000, function()
      return rpc("nvim_exec_lua", "return vim.snippet.active()", {}) == true
    end, 20),
    "native snippet placeholders"
  )
  eq("@if()", rpc("nvim_get_current_line"), "expanded Edge condition")
  eq("@end", rpc("nvim_eval", "getline(3)"), "expanded Edge closing tag")
  eq("", rpc("nvim_eval", "v:errmsg"), "native completion errors")
  rpc("nvim_exec_lua", "dofile('tests/snippets.lua')", {})
end)
vim.fn.jobstop(child)
assert(ok, err)
