local h = require("tests.helpers")
local eq, fixture = h.eq, h.fixture
local edge = require("edgejs")
local complete = h.complete

fixture("package.json", { "{}" })
fixture("adonisrc.ts")
local plain = fixture("plain/resources/views/page.edge")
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
