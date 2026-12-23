local h = require("tests.helpers")
local eq, fixture = h.eq, h.fixture
local replace = h.replace

local previous = vim.g.html_indent_inctags
vim.g.html_indent_inctags = "p"
vim.cmd.edit(fixture("editing.edge"))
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
eq(4, vim.fn.foldlevel(5), "each inside p, if and div")
eq(3, vim.fn.foldlevel(7), "closing p inside if and div")
eq(2, vim.fn.foldlevel(8), "elseif after p")
eq(1, vim.fn.foldlevel(13), "closing div")
replace({ "<div>", "  @each (item in items)", "    {{ item }}", "  @end", "</div>" })
vim.api.nvim_win_set_cursor(0, { 2, 0 })
vim.cmd("normal! zR")
vim.cmd("normal! za")
eq(2, vim.fn.foldclosed(3), "close spaced each directive")
eq(4, vim.fn.foldclosedend(3), "each fold includes its closing directive")
vim.cmd("normal! za")
eq(-1, vim.fn.foldclosed(3), "reopen each fold")
vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.cmd("normal! za")
eq(1, vim.fn.foldclosed(3), "close div around each")
eq(5, vim.fn.foldclosedend(3), "div fold includes its closing tag")
vim.cmd("normal! za")
eq(-1, vim.fn.foldclosed(3), "reopen div fold")

replace({
  '<section title="{{ a > b }}">',
  "  <input disabled>",
  "  <section />",
  "  <span>inline</span>",
  "  {{--",
  "  <section>",
  "  --}}",
  "  <!--",
  "  <section>",
  "  -->",
  "  <my-card",
  '    title="{{ title }}">',
  "    text",
  "  </my-card>",
  "</section>",
  "after",
})
eq(1, vim.fn.foldlevel(10), "ignore void, self-closing, inline and commented tags")
eq(2, vim.fn.foldlevel(11), "start fold at first line of multiline tag")
eq(2, vim.fn.foldlevel(14), "include closing custom element")
eq(0, vim.fn.foldlevel(16), "after section")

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

vim.cmd("silent normal! gg=G")
for i, indent in ipairs({ 0, 2, 4, 2, 0, 2, 4, 6, 4, 2, 0, 0 }) do
  eq(indent, vim.fn.indent(i), "named close indent " .. i)
end
eq(3, vim.fn.foldlevel(8), "nested session blocks")
eq(0, vim.fn.foldlevel(12), "named closes end folds")

for _, block in ipairs({
  { "@if()", "", "@elseif()", "", "@else", "", "@end" },
  { "@each(item in array)", "", "@end" },
}) do
  replace({ "<body>", "  @inertia()", "  ", "  <div>", "    text", "  </div>", "</body>" })
  vim.wo.foldlevel = 99
  vim.cmd("normal! 4Gzc")
  eq(4, vim.fn.foldclosed(4), "close sibling div before insertion")
  vim.api.nvim_win_set_cursor(0, { 3, 1 })
  vim.fn.feedkeys(vim.keycode("A" .. table.concat(block, "<CR>") .. "<Esc>"), "xt")
  vim.api.nvim_win_set_cursor(0, { 3, 2 })
  vim.cmd("normal! zc")
  eq(3, vim.fn.foldclosed(4), "close newly typed empty " .. block[1])
  eq(2 + #block, vim.fn.foldclosedend(4), "include @end and leave body open")
  eq(3 + #block, vim.fn.foldclosed(3 + #block), "keep sibling div closed")
  vim.cmd("normal! zo")
end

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
vim.g.html_indent_inctags = previous
