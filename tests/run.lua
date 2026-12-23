-- Run from the repository root with nvim --clean -n --headless -l tests/run.lua
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.opt.showmode = false
vim.cmd("filetype off")
vim.cmd("filetype plugin indent on")
vim.cmd("syntax enable")
vim.cmd("runtime plugin/edgejs.lua")
local edge = require("edgejs")
local completion = require("edgejs.completion")
local tmp = vim.fn.tempname()

local function report(message)
  io.stdout:write(message, "\n")
  io.stdout:flush()
end

local function eq(expected, actual, label)
  assert(
    vim.deep_equal(expected, actual),
    ("%s: expected %s, got %s"):format(label, vim.inspect(expected), vim.inspect(actual))
  )
end

local function syntax(line, text, group)
  local col = assert(vim.fn.getline(line):find(text, 1, true))
  eq(group, vim.fn.synIDattr(vim.fn.synID(line, col, 1), "name"), text)
end

local function complete(line, col)
  local items = {}
  for _, item in ipairs(completion.items(0, 0, line, col or #line)) do
    local edit = item.textEdit
    items[item.label] = line:sub(1, edit.range.start.character)
      .. edit.newText
      .. line:sub(edit.range["end"].character + 1)
  end
  return items
end

local function fixture(file, lines)
  local path = tmp .. "/" .. file
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile(lines or {}, path)
  return path
end

local function getClient()
  local clients = vim.lsp.get_clients({ name = "edgejs", bufnr = 0 })
  eq(1, #clients, "one Edge client attached")
  return clients[1]
end

local function request(client, buf, row, col)
  local response, err = client:request_sync("textDocument/completion", {
    textDocument = { uri = vim.uri_from_bufnr(buf) },
    position = { line = row, character = col },
  }, 1000, buf)
  assert(response, err)
  assert(not response.err, vim.inspect(response.err))
  eq(true, response.result.isIncomplete, "refresh suggestions while typing")
  eq({}, client.requests, "request completed")
  local items = {}
  for _, item in ipairs(response.result.items) do
    eq(nil, items[item.label], "unique LSP completion " .. item.label)
    items[item.label] = item
  end
  return items
end

local function testNativeCompletion()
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
  end)
  vim.fn.jobstop(child)
  assert(ok, err)
end

local function testLazyLoading()
  local lazy = vim.fs.joinpath(vim.fn.stdpath("data"), "lazy", "lazy.nvim")
  if vim.fn.isdirectory(lazy) == 0 then
    report("- Lazy loading skipped (lazy.nvim not installed)")
    return false
  end
  fixture("lazy/package.json", { "{}" })
  local html = fixture("lazy/index.html")
  local page = fixture("lazy/resources/views/home.edge", { "<!DOCTYPE html>", "<html>@debugger</html>" })
  for ext, ft in pairs({ edge = "edge", js = "javascript", ts = "typescript" }) do
    local file = ext == "edge" and page or fixture("lazy/app." .. ext, { "view.render('home')" })
    local cmd = { vim.v.progpath, "--clean", "-n", "--headless", "-l", "tests/lazy.lua", lazy, html, file, ft }
    local result = vim.system(cmd, { text = true, env = { XDG_CACHE_HOME = tmp } }):wait(10000)
    eq(0, result.code, ft .. " lazy loading: " .. result.stderr)
  end
  report("✓ Lazy loading")
  return true
end

local function test()
  local doc = fixture("doc/edgejs.txt", vim.fn.readfile("doc/edgejs.txt"))
  vim.cmd.helptags(vim.fs.dirname(doc))
  vim.opt.runtimepath:prepend(tmp)
  vim.cmd.help("edgejs")
  eq(doc, vim.api.nvim_buf_get_name(0), "native help")
  vim.cmd.helpclose()
  vim.opt.runtimepath:remove(tmp)
  local spec = dofile("examples/lazyvim.lua")
  eq(1, #spec, "single plugin spec")
  local emmet = {
    servers = {
      emmet_language_server = {
        filetypes = { "html" },
        init_options = {
          includeLanguages = { vue = "html" },
        },
      },
    },
  }
  dofile("examples/emmet.lua")[1].opts(nil, emmet)
  eq({ "html", "edge" }, emmet.servers.emmet_language_server.filetypes, "Emmet filetypes")
  eq(
    { vue = "html", edge = "html" },
    emmet.servers.emmet_language_server.init_options.includeLanguages,
    "Emmet aliases"
  )
  vim.g.html_indent_inctags = "p"
  vim.cmd.edit(fixture("template.edge", {
    "<html>",
    "<head>",
    [[  <meta name="description" content="{{ appName }} &mdash; {{ pageTitle }}">]],
    [[  <link rel="icon" href="{{ asset('resources/icon.png') }}" sizes="32x32">]],
    "  @inertiaHead()",
    "  @vite(['app.ts', `pages/${page.component}.vue`])",
    "</head>",
    "<body>",
    "  @inertia()",
    "</body>",
    "</html>",
  }))
  eq("edge", vim.bo.filetype, "filetype")
  report("✓ Filetype detection")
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
  eq("{{-- %s --}}", vim.bo.commentstring, "comments")
  syntax(3, "appName", "edgeExpression")
  syntax(3, "pageTitle", "edgeExpression")
  syntax(4, "asset", "edgeCall")
  syntax(4, "resources", "javaScriptStringS")
  syntax(4, "sizes", "htmlArg")
  syntax(5, "@inertiaHead", "edgeTag")
  syntax(6, "@vite", "edgeTag")
  syntax(6, "page.component", "javaScriptEmbed")
  syntax(9, "@inertia", "edgeTag")
  syntax(11, "html", "htmlTagName")
  eq({}, complete("@include('"), "missing view directory")

  local function replace(lines)
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
    vim.cmd("syntax sync fromstart")
  end
  replace({
    "{{{ await render({ a: true }) }}}",
    "@{{ escaped }}",
    "{{--",
    "@if(false)",
    "--}}",
    "{{",
    "  user.name",
    "}}",
    "@!custom.foo('x')~",
    "<div>text</div>",
    "@@if(true)",
    "@if  (false)~",
    "@end",
    "@pushOnceTo('scripts')",
    "@pushTo('scripts')",
    "@end",
    "@end",
    "name@example.com",
  })
  syntax(1, "await", "javaScriptStatement")
  syntax(1, "true", "javaScriptBoolean")
  syntax(1, "}}}", "edgeDelimiter")
  syntax(2, "escaped", "")
  syntax(4, "@if", "edgeComment")
  syntax(7, "user", "edgeExpression")
  syntax(9, "@!", "edgeTag")
  syntax(9, "~", "edgeTrim")
  syntax(10, "div", "htmlTagName")
  syntax(11, "@@if", "edgeTag")
  syntax(12, "false", "javaScriptBoolean")
  syntax(12, "~", "edgeTrim")
  syntax(18, "@", "")
  eq(0, vim.fn.foldlevel(11), "escaped directive and comment")
  eq(2, vim.fn.foldlevel(15), "nested stack folds")
  eq(0, vim.fn.foldlevel(18), "stack fold end")

  vim.bo.shiftwidth = 2
  vim.bo.expandtab = true
  replace({
    "<div>",
    "@if(ok)",
    "<p>",
    "@each(u in users)",
    "{{ u }}",
    "@end",
    "</p>",
    "@elseif(other)",
    "@!component('button')",
    "@else",
    "@include('partial')",
    "@end",
    "</div>",
  })
  vim.cmd("silent normal! gg=G")
  for i, indent in ipairs({ 0, 2, 4, 6, 8, 6, 4, 2, 4, 2, 4, 2, 0 }) do
    eq(indent, vim.fn.indent(i), "indent line " .. i)
  end
  eq(2, vim.fn.foldlevel(5), "nested fold")
  eq(1, vim.fn.foldlevel(7), "outer fold")
  eq(0, vim.fn.foldlevel(13), "after fold")
  replace({ "<div>", "  @each (item in items)", "    {{ item }}", "  @end", "</div>" })
  vim.api.nvim_win_set_cursor(0, { 2, 0 })
  vim.cmd("normal! zR")
  vim.cmd("normal! za")
  eq(2, vim.fn.foldclosed(3), "close spaced each directive")
  eq(4, vim.fn.foldclosedend(3), "each fold includes its closing directive")
  vim.cmd("normal! za")
  eq(-1, vim.fn.foldclosed(3), "reopen each fold")
  replace({
    "@can('edit', post)",
    "@inputError('title')",
    "@debugger",
    "@endinputError~",
    "@else",
    "@errors()",
    "@flashMessage('success')",
    "@dump(value)",
    "@endflashMessage",
    "@enderrors",
    "@endcan",
    "@viteReactRefresh()",
  })
  syntax(3, "@debugger", "edgeTag")
  syntax(4, "@endinputError", "edgeTag")
  report("✓ Syntax highlighting")
  vim.cmd("silent normal! gg=G")
  for i, indent in ipairs({ 0, 2, 4, 2, 0, 2, 4, 6, 4, 2, 0, 0 }) do
    eq(indent, vim.fn.indent(i), "named close indent " .. i)
  end
  eq(3, vim.fn.foldlevel(8), "nested session blocks")
  eq(0, vim.fn.foldlevel(12), "named closes end folds")
  report("✓ Indentation and folding")
  local function typeLine(text)
    replace({ "" })
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    vim.fn.feedkeys(vim.keycode("i" .. text .. "<Esc>"), "xt")
    return vim.api.nvim_buf_get_lines(0, 0, -1, false)
  end
  eq({ "<div>text</div>" }, typeLine("<lt>div>text"), "close HTML tag")
  eq({ "<br>" }, typeLine("<lt>br>"), "void HTML element")
  eq({ "<div>", "  text", "</div>" }, typeLine("<lt>div><CR>text"), "split HTML pair")
  eq({ "{{-- text --}}" }, typeLine("{{-- text "), "comment pair")
  vim.cmd("edit!")

  testNativeCompletion()
  report("✓ Native completion")
  local lazyTested = testLazyLoading()

  fixture("package.json", { "{}" })
  fixture("adonisrc.ts")
  local plain = fixture("plain/resources/views/page.edge", { "@deb", "é😀 {{ insp", "@dd" })
  fixture("plain/package.json", { [[{"dependencies":{"edge.js":"^6.0.0"}}]] })
  fixture("plain/resources/views/components/button.edge")
  local custom = fixture("plain/resources/views/components/can.edge")
  vim.cmd.edit(plain)
  local plainMenu = complete("@")
  eq("@debugger", plainMenu["@debugger"], "standalone debugger")
  eq("@!can($1)$0", complete("@!ca").can, "standalone component with an AdonisJS name")
  eq(custom, edge.component(0, "can"), "standalone component navigation")
  eq("@!button($1)$0", complete("@!bu").button, "standalone component")
  eq("@include('page", complete("@include('pa").page, "standalone view")
  for name in
    ("can cannot endcan endcannot flashMessage endflashMessage inputError endinputError error errors enderror enderrors dd dump vite viteReactRefresh inertia inertiaHead entryPointScripts entryPointStyles"):gmatch(
      "%S+"
    )
  do
    eq(nil, plainMenu["@" .. name], "standalone tag " .. name)
    eq(nil, complete(name)[name], "standalone bare tag " .. name)
  end
  for name in
    ("app qs request routes routesJSON config config.has route signedRoute urlFor signedUrlFor formAttributes asset csrfField flashMessages auth t cspNonce"):gmatch(
      "%S+"
    )
  do
    eq(nil, complete("{{ " .. name)[name], "standalone helper " .. name)
  end
  eq("{{ inspect(${1:value})", complete("{{ insp").inspect, "standalone Edge helper")
  local plainBuf = vim.api.nvim_get_current_buf()
  vim.cmd.edit(fixture("plain/app.js"))
  eq(nil, complete("rou").route, "standalone JS helpers")
  eq("edge.render('page", complete("edge.render('pa").page, "standalone JS views")
  for _, marker in ipairs({ "adonisrc.js", ".adonisrc.json" }) do
    fixture(marker .. "-app/" .. marker)
    vim.cmd.edit(fixture(marker .. "-app/home.edge"))
    eq("@dd(${1:value})", complete("@dd")["@dd"], marker)
  end
  for _, field in ipairs({ "dependencies", "devDependencies" }) do
    fixture(field .. "/package.json", { '{"' .. field .. '":{"@adonisjs/core":"^7.0.0"}}' })
    vim.cmd.edit(fixture(field .. "/home.edge"))
    eq("@dump(${1:value})", complete("@du")["@dump"], field)
  end
  fixture("invalid/package.json", { "{" })
  vim.cmd.edit(fixture("invalid/home.edge"))
  eq(nil, complete("@ca")["@can"], "invalid package.json")
  vim.cmd.edit(plain)
  eq(nil, complete("@vi")["@vite"], "return to standalone project")
  report("✓ AdonisJS detection")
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
  eq(client.id, getClient().id, "reuse across projects")
  local debugger = request(client, plainBuf, 0, 4)["@debugger"]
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
  eq("  @inertiaHead()$0", complete("  @iner")["@inertiaHead"], "snippet")
  eq("  @debugger", complete("  @deb")["@debugger"], "debugger without parentheses")
  eq("@debugger", complete("deb").debugger, "bare debugger")
  eq("@debugger~", complete("@deb~", 4)["@debugger"], "debugger with trim")
  eq("@debugger", complete("@debugger", 4)["@debugger"], "complete in middle of directive")
  eq("@dd(${1:value})", complete("@dd")["@dd"], "AdonisJS dump and die")
  eq("@dump(${1:value})", complete("@du")["@dump"], "AdonisJS dump")
  local menu = complete("@")
  for name in
    ("app request qs config config.has routes routesJSON route signedRoute urlFor signedUrlFor formAttributes"):gmatch(
      "%S+"
    )
  do
    assert(complete("{{ " .. name)[name], "AdonisJS helper " .. name)
    eq(nil, menu["@" .. name], "helper is not a tag " .. name)
  end
  for name in
    ([[
    if elseif else unless each component slot inject include includeIf let assign eval newError debugger
    stack pushTo pushOnceTo pushToTop pushOnceToTop end
    svg markdown markdownSlot dd dump vite viteReactRefresh inertia inertiaHead
    flashMessage error errors inputError can cannot layout section set super entryPointScripts entryPointStyles
  ]]):gmatch("%S+")
  do
    assert(menu["@" .. name], "missing directive @" .. name)
    assert(complete(name)[name], "missing bare trigger " .. name)
  end
  for name in
    ([[
    if unless each component slot section pushTo pushOnceTo pushToTop pushOnceToTop
    can cannot error errors inputError flashMessage
  ]]):gmatch("%S+")
  do
    local close = "@end" .. name
    eq(close, menu[close], "named close " .. close)
  end
  eq(nil, menu["@enddebugger"], "debugger is inline")
  eq(nil, complete("@!deb")["@debugger"], "debugger is not a component")
  eq({}, complete("user@deb"), "no directives in emails")
  local added = fixture("resources/views/new.edge")
  vim.api.nvim_exec_autocmds("BufWritePost", { pattern = added })
  eq(added, edge.resolve(0, "new", false), "new view indexed after write")
  vim.fn.delete(added)
  vim.api.nvim_exec_autocmds("BufDelete", { pattern = added })
  eq(nil, edge.resolve(0, "new", false), "removed view no longer indexed")
  local snippets = require("edgejs.snippets")
  eq(20, vim.tbl_count(snippets.directives), "official directives")
  eq(38, vim.tbl_count(snippets.helpers), "official helpers")
  for label, body in pairs(snippets.directives) do
    eq(body, complete(label)[label], "directive " .. label)
  end
  for label, body in pairs(snippets.builtin) do
    local key = "@" .. label
    eq("@" .. (label:match("^!") or "") .. body, complete("@" .. label)[key], "builtin " .. label)
  end
  for label, body in pairs(snippets.helpers) do
    eq("{{ " .. body, complete("{{ " .. label)[label], "helper " .. label)
  end
  eq({}, complete("@vite('"), "unrelated string")
  eq({}, complete("@include('home', '"), "second argument")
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
  report("✓ View navigation")
  vim.cmd.edit(tmp .. "/shared/other.html")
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
  report("✓ LSP integration")
  vim.cmd.enew()
  for _, group in pairs(snippets) do
    for label, body in pairs(group) do
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { "" })
      vim.api.nvim_win_set_cursor(0, { 1, 0 })
      local ok, err = pcall(vim.snippet.expand, body)
      assert(ok, label .. ": " .. tostring(err))
      vim.snippet.stop()
    end
  end
  return lazyTested
end

local ok, result = xpcall(test, debug.traceback)
vim.fn.delete(tmp, "rf")
assert(ok, result)
report(result and "\nAll tests passed." or "\nAll remaining tests passed. Lazy loading was skipped.")
