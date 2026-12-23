local h = require("tests.helpers")
local eq, fixture = h.eq, h.fixture
local replace = h.replace

local function syntax(line, text, group)
  local col = assert(vim.fn.getline(line):find(text, 1, true))
  eq(group, vim.fn.synIDattr(vim.fn.synID(line, col, 1), "name"), text)
end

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

replace({ "@can('edit', post)", "@inputError('title')", "@debugger", "@endinputError~" })
syntax(3, "@debugger", "edgeTag")
syntax(4, "@endinputError", "edgeTag")
