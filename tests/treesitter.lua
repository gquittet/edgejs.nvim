local h = require("tests.helpers")
local eq = h.eq

vim.cmd.edit(h.fixture("treesitter.edge", {
  "@if(user)",
  [[<a href="{{ url }}">{{{ label }}}</a>]],
  "@end",
  "{{-- {{ ignored }} --}}",
  "@{{ client }}",
  "@@if(escaped)",
}))

if not vim.treesitter.language.add("edge") then
  eq(nil, vim.b.ts_highlight, "no highlighter without the Edge parser")
  eq("edge", vim.bo.syntax, "Vim syntax fallback")
  return false
end

eq(true, vim.b.ts_highlight, "automatic Edge highlighting")
local parser = assert(vim.treesitter.get_parser())
parser:parse(true)

local function highlight(line, text, expected)
  local col = assert(vim.fn.getline(line):find(text, 1, true)) - 1
  for _, capture in ipairs(vim.treesitter.get_captures_at_pos(0, line - 1, col)) do
    if capture.lang == "edge" and capture.capture == expected then
      return
    end
  end
  error("missing " .. expected .. " on " .. text)
end

highlight(1, "if", "keyword")
highlight(2, "{{{", "punctuation.special")
highlight(3, "end", "keyword")
highlight(4, "ignored", "comment")

local children = parser:children()
if vim.treesitter.language.add("html") then
  local html = children.html:trees()
  eq(1, vim.tbl_count(html), "combined HTML fragments")
  eq(false, html[next(html)]:root():has_error(), "HTML attribute across an expression")
end
if vim.treesitter.language.add("javascript") then
  local expressions = {}
  for _, tree in pairs(children.javascript:trees()) do
    table.insert(expressions, vim.trim(vim.treesitter.get_node_text(tree:root(), 0)))
  end
  table.sort(expressions)
  eq({ "label", "url", "user" }, expressions, "only directive arguments and unescaped expressions")
end

vim.bo.filetype = "html"
eq(nil, vim.b.ts_highlight, "stop Edge highlighting on filetype change")
eq("html", vim.bo.syntax, "restore HTML syntax")
return true
