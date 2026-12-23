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

local function noBlockMappings()
  for _, mode in ipairs({ "o", "x" }) do
    for _, key in ipairs({ "ao", "io" }) do
      eq("", vim.fn.maparg(key, mode), "no " .. mode .. " mapping for " .. key)
    end
  end
end

if not vim.treesitter.language.add("edge") then
  noBlockMappings()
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

h.replace({
  "<div>",
  "  @if(user)",
  "    <p>{{ user }}</p>",
  "  @elseif(users)",
  "    @each(item in users)",
  "      {{ item }}",
  "    @end",
  "  @else",
  "    None",
  "  @end",
  "  @component('card')",
  "    @slot('title')",
  "      Title",
  "    @end",
  "  @end",
  "  @!component('button')",
  "  @if(hidden)",
  "  @end",
  "</div>",
})
local root = parser:parse()[1]:root()
local query = assert(vim.treesitter.query.get("edge", "textobjects"))
local ranges = { ["block.outer"] = {}, ["block.inner"] = {} }
for _, match in query:iter_matches(root, 0, 0, -1, { all = true }) do
  for id, nodes in pairs(match) do
    local first, startCol = nodes[1]:start()
    local last, endCol = nodes[#nodes]:end_()
    eq({ 0, 0 }, { startCol, endCol }, "capture complete lines")
    table.insert(ranges[query.captures[id]], { first + 1, last })
  end
end
for _, spans in pairs(ranges) do
  table.sort(spans, function(a, b)
    return a[1] < b[1]
  end)
end
eq({ { 2, 10 }, { 5, 7 }, { 11, 15 }, { 12, 14 }, { 17, 18 } }, ranges["block.outer"], "complete Edge blocks")
eq({ { 3, 9 }, { 6, 6 }, { 12, 14 }, { 13, 13 } }, ranges["block.inner"], "all branches and nonempty bodies")

local template = vim.api.nvim_buf_get_lines(0, 0, -1, false)
local function operate(keys, row, col)
  vim.api.nvim_win_set_cursor(0, { row, col or 0 })
  vim.fn.feedkeys(vim.keycode(keys), "xt")
end

vim.cmd("normal! zM")
operate("yao", 3, 5)
eq(vim.list_slice(template, 2, 10), vim.fn.getreginfo("0").regcontents, "exclude folded HTML parent")
vim.cmd("normal! zR")
operate("yio", 4)
eq(vim.list_slice(template, 3, 9), vim.fn.getreginfo("0").regcontents, "include all branches")
operate("vaoy", 6, 10)
eq(vim.list_slice(template, 5, 7), vim.fn.getreginfo("0").regcontents, "nearest loop from an expression")
operate("vioy", 13)
eq({ template[13] }, vim.fn.getreginfo("0").regcontents, "slot contents")
operate("yao", 15)
eq(vim.list_slice(template, 11, 15), vim.fn.getreginfo("0").regcontents, "component from closing directive")
operate("dao", 1)
operate("dio", 17)
eq(template, vim.api.nvim_buf_get_lines(0, 0, -1, false), "ignore missing block and empty body")

local lines = { "<div>", "  @if(ok)", "    text", "  @end", "</div>" }
for keys, expected in pairs({
  dao = { "<div>", "</div>" },
  dio = { "<div>", "@if(ok)", "@end", "</div>" },
  ["caonew<Esc>"] = { "<div>", "new", "</div>" },
  ["cionew<Esc>"] = { "<div>", "@if(ok)", "new", "@end", "</div>" },
}) do
  h.replace(lines)
  operate(keys, 3)
  eq(expected, vim.tbl_map(vim.trim, vim.api.nvim_buf_get_lines(0, 0, -1, false)), keys)
end

vim.bo.filetype = "html"
noBlockMappings()
eq(nil, vim.b.ts_highlight, "stop Edge highlighting on filetype change")
eq("html", vim.bo.syntax, "restore HTML syntax")
vim.keymap.set("o", "ao", "iw", { buffer = true })
vim.keymap.set("x", "io", "aw", { buffer = true })
vim.bo.filetype = "edge"
eq("iw", vim.fn.maparg("ao", "o"), "preserve explicit operator mapping")
eq("aw", vim.fn.maparg("io", "x"), "preserve explicit visual mapping")
vim.bo.filetype = "html"
eq("iw", vim.fn.maparg("ao", "o"), "keep original operator mapping after cleanup")
eq("aw", vim.fn.maparg("io", "x"), "keep original visual mapping after cleanup")
return true
