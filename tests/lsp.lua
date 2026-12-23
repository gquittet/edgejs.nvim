local h = require("tests.helpers")
local eq, fixture = h.eq, h.fixture
local edge = require("edgejs")
local completion = require("edgejs.completion")
local getClient, request = h.getClient, h.request

fixture("package.json", { "{}" })
fixture("adonisrc.ts")
local plain = fixture("plain/resources/views/page.edge", { "@deb", "é😀 {{ insp", "@dd", "@!com" })
fixture("plain/package.json", { [[{"dependencies":{"edge.js":"^6.0.0"}}]] })

vim.cmd.edit(plain)
local plainBuf = vim.api.nvim_get_current_buf()
local client = getClient()
eq("utf-16", client.offset_encoding, "protocol encoding")
assert(client:supports_method("textDocument/completion"))
assert(not client:supports_method("textDocument/formatting"))
assert(vim.tbl_contains(client.server_capabilities.completionProvider.triggerCharacters, "@"))

local filter = dofile("examples/blink-edge.lua")[1].opts.sources.providers.snippets.transform_items
local duplicate = { label = "@debugger", insertText = "@debugger" }
local custom = { label = "@debugger", insertText = "@debugger~" }
local other = { label = "@include" }
local suggestions = { duplicate, custom, other }
eq({ custom, other }, filter({ bufnr = 0 }, suggestions), "hide only the identical debugger snippet")

vim.cmd.edit(fixture("resources/views/home.edge"))
eq(client.id, getClient().id, "reuse across projects")
local debugger = request(client, plainBuf, 0, 4)["@debugger"]
eq("debugger", debugger.filterText, "filter @deb by the text after @")
eq("component", request(client, plainBuf, 3, 5)["@!component"].filterText, "filter @!com by the text after @!")
eq("debugger", debugger.textEdit.newText, "LSP directive insertion")
eq(vim.lsp.protocol.InsertTextFormat.Snippet, debugger.insertTextFormat, "LSP snippet")
eq({}, request(client, plainBuf, 2, 3), "resolve project by document URI")
local unicode = request(client, plainBuf, 1, 11).inspect
eq(
  { start = { line = 1, character = 7 }, ["end"] = { line = 1, character = 11 } },
  unicode.textEdit.range,
  "UTF-16 range"
)
eq(0, #completion.items(plainBuf, 0, "@dd", 3), "use source buffer instead of current project")

vim.cmd.edit(fixture("shared/other.html"))
eq("html", vim.bo.filetype, "plain HTML")
eq({}, vim.lsp.get_clients({ name = "edgejs", bufnr = 0 }), "no HTML attachment")
eq("manual", vim.wo.foldmethod, "HTML fold method")
eq("0", vim.wo.foldexpr, "HTML fold expression")
eq("<!-- %s -->", vim.bo.commentstring, "HTML comments")
eq("", vim.fn.maparg("gf", "n"), "HTML mapping")
fixture("other/package.json", { "{}" })
vim.cmd.edit(fixture("other/index.ts"))
eq({}, vim.lsp.get_clients({ name = "edgejs", bufnr = 0 }), "unrelated TS project")
edge.setup({ completion = { enabled = false } })
assert(
  vim.wait(1000, function()
    return vim.lsp.get_client_by_id(client.id) == nil
  end),
  "clean shutdown"
)
vim.cmd.edit(fixture("disabled.edge"))
eq({}, vim.lsp.get_clients({ name = "edgejs" }), "completion disabled")
eq("edge", vim.bo.syntax, "syntax with completion disabled")
eq(suggestions, filter({ bufnr = 0 }, suggestions), "keep snippets without Edge completion")
edge.setup({})
vim.cmd.edit(fixture("enabled.edge"))
assert(getClient().id ~= client.id, "client restarted")
vim.bo.filetype = "html"
eq({}, vim.lsp.get_clients({ name = "edgejs", bufnr = 0 }), "detach on filetype change")
