local h = require("tests.helpers")
local eq, fixture = h.eq, h.fixture
local complete = h.complete

vim.cmd.edit(fixture("empty/template.edge"))
eq({}, complete("@include('"), "missing view directory")

fixture("app/adonisrc.ts")
vim.cmd.edit(fixture("app/resources/views/home.edge"))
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
