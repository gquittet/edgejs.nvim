local h = require("tests.helpers")
local eq, fixture = h.eq, h.fixture
local edge = require("edgejs")
local snippets = require("edgejs.snippets")
local complete, getClient, request = h.complete, h.getClient, h.request

fixture("package.json", { "{}" })
fixture("adonisrc.ts")

local page = fixture("resources/views/home.edge", {
  "@include('partials/header')",
  "@includeIf(ok, 'ui::card')",
  '@!component("components/form/button")',
  "@!form.button()",
  "@ui.modal()",
  "@end",
  "@include('missing')",
})
local header = fixture("resources/views/partials/header.edge")
local button = fixture("resources/views/components/form/button.edge")
local modal = fixture("shared/components/modal.edge")
local card = fixture("shared/card.edge")
fixture("shared/other.html")
fixture("resources/views/components/vite.edge")
local group = fixture("resources/views/components/button-group/base_test/index.edge")
local pkg = fixture("node_modules/@dimer/components/alert-box.edge")
edge.setup({ disks = { ui = "shared", docs = "@dimer", missing = "absent" } })
vim.cmd.edit(page)
eq(nil, edge.component(0, "vite"), "built-in tags take precedence")

local client = getClient()
eq(group, edge.resolve(0, "buttonGroup.baseTest", true), "nested index shorthand")
eq(pkg, edge.resolve(0, "docs.alertBox", true), "package disk")
eq(header, edge.resolve(0, "partials.header", false), "dot notation")
eq("home", edge.reference("@layout('home')"), "legacy layout")
eq(header, edge.resolve(0, "default::partials/header.edge", false), "explicit default disk")
eq(card, edge.resolve(0, "ui::card.edge", false), "explicit extension")
eq(nil, edge.resolve(0, "unknown::card", false), "unknown disk")
eq(nil, edge.resolve(0, "ui::../resources/views/home", false), "outside disk")
eq("ui::card", edge.reference([[ @includeIf(can(user, 'read'), 'ui::card')]]), "nested condition")
eq("@include('partials/header", complete("@include('partials/he")["partials/header"], "path edit")
eq("@includeIf(ok, 'ui::card", complete("@includeIf(ok, 'ui::c")["ui::card"], "named disk")
eq("@include('home')", complete("@include('hoXYZ')", 12).home, "replace suffix before quote")
eq("@include('home", complete("@include(' ho ").home, "normalized prefix")
eq("@layout('home", complete("@layout('ho").home, "layout completion")
eq("@!docs.alertBox($1)$0", complete("@!docs.a")["docs.alertBox"], "package component completion")
eq("@!form.button($1)$0", complete("@!form.b")["form.button"], "inline shortcut")
eq("@ui.modal($1)\n  $0\n@end", complete("@ui.")["ui.modal"], "block shortcut")

local added = fixture("resources/views/new.edge")
vim.api.nvim_exec_autocmds("BufWritePost", { pattern = added })
eq(added, edge.resolve(0, "new", false), "new view indexed after write")
vim.fn.delete(added)
vim.api.nvim_exec_autocmds("BufDelete", { pattern = added })
eq(nil, edge.resolve(0, "new", false), "removed view no longer indexed")

eq(1, vim.fn.foldlevel(5), "component fold")
for row, path in ipairs({ header, card, button, button, modal }) do
  vim.api.nvim_win_set_cursor(0, { row, 0 })
  vim.cmd("normal gf")
  eq(path, vim.api.nvim_buf_get_name(0), "gf line " .. row)
  vim.cmd.edit(page)
end
vim.api.nvim_win_set_cursor(0, { 7, 0 })
local warning = vim.fn.execute("normal gf")
eq("Edge view not found: missing", vim.trim(warning), "missing view warning")
eq(page, vim.api.nvim_buf_get_name(0), "missing view")
for _, ext in ipairs({ "ts", "js" }) do
  local controller = fixture("app/controller." .. ext, {
    "return view.render('partials.header', { user })",
    'ctx.View.renderSync("ui::card")',
    "edge.render('home'); Edge.renderSync('partials/header')",
    "edge.render('home')",
  })
  vim.cmd.edit(controller)
  eq(client.id, getClient().id, "reuse for " .. ext)
  local view = request(client, 0, 0, #"return view.render('partials.he")["partials/header"]
  eq("partials/header", view.textEdit.newText, "LSP view in " .. ext)
  eq(vim.lsp.protocol.InsertTextFormat.PlainText, view.insertTextFormat, "LSP path format")
  if ext == "js" then
    eq(snippets.helpers.route, complete("rou").route, "controller helper")
  end
  eq(
    "return view.render('partials/header",
    complete("return view.render('partials.he")["partials/header"],
    "controller completion"
  )
  eq('Edge.renderSync("ui::card', complete('Edge.renderSync("ui::c')["ui::card"], "sync completion")
  eq({}, complete("view.render('home', '"), "controller second argument")
  eq({}, complete("@ine"), "no Edge directives in controllers")
  for row, path in ipairs({ header, card, header, page }) do
    vim.cmd.edit(controller)
    vim.api.nvim_win_set_cursor(0, { row, row == 3 and 40 or 14 })
    vim.cmd("normal gf")
    eq(path, vim.api.nvim_buf_get_name(0), ext .. " render link " .. row)
  end
end
eq(nil, edge.controller("preview.render('home')"), "unrelated receiver")
eq(nil, edge.controller("view.render('home' + suffix)"), "dynamic reference")
eq(nil, edge.controller("// view.render('home')"), "commented render")
vim.keymap.set("n", "gf", "<Nop>")
vim.cmd.edit(fixture("app/custom.ts"))
eq("<Nop>", vim.fn.maparg("gf", "n"), "user mapping preserved")
vim.keymap.del("n", "gf")

edge.setup({})
