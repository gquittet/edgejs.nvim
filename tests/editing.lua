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

vim.cmd("silent normal! gg=G")
for i, indent in ipairs({ 0, 2, 4, 2, 0, 2, 4, 6, 4, 2, 0, 0 }) do
  eq(indent, vim.fn.indent(i), "named close indent " .. i)
end
eq(3, vim.fn.foldlevel(8), "nested session blocks")
eq(0, vim.fn.foldlevel(12), "named closes end folds")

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
