local edge = require("edgejs")
local snippets = require("edgejs.snippets")
local M = {}
local legacy = {
  layout = true,
  section = true,
  ["!section"] = true,
  set = true,
  super = true,
  entryPointScripts = true,
  entryPointStyles = true,
}

-- The engine uses zero-based rows and byte columns, like the Neovim buffer API.
function M.items(buf, row, text, col)
  local line = text:sub(1, col)
  local ft = vim.bo[buf].filetype
  local isEdge = ft == "edge"
  local adonis = edge.isAdonis(buf)
  local function tagEnabled(name)
    return adonis or not edge.isAdonisTag(name)
  end
  local parse = isEdge and edge.reference or edge.controller
  local value, offset, closing, quote = parse(line, col)
  local finish = col
  local items = {}

  local function add(label, text, snippet, filterText)
    table.insert(items, {
      label = label,
      filterText = filterText,
      detail = snippet and "Edge" or (label:match("^(.-)::") or "default"),
      deprecated = snippet and legacy[(label:gsub("^@", ""))] or false,
      kind = snippet and vim.lsp.protocol.CompletionItemKind.Snippet or vim.lsp.protocol.CompletionItemKind.File,
      insertTextFormat = snippet and vim.lsp.protocol.InsertTextFormat.Snippet
        or vim.lsp.protocol.InsertTextFormat.PlainText,
      textEdit = {
        newText = text,
        range = {
          start = { line = row, character = offset },
          ["end"] = { line = row, character = finish },
        },
      },
    })
  end

  if value then
    if closing ~= "" then
      return items
    end
    local normalized = edge.normalize(value)
    local stop = text:find(quote, col + 1, true)
    finish = stop and stop - 1 or col
    for _, name in ipairs(edge.views(buf, false)) do
      if vim.startswith(name, normalized) or vim.startswith(name, value) then
        add(name, name)
      end
    end
    return items
  end

  local bang, tag = line:match("^%s*@(!?)([%w_.-]*)$")
  if isEdge and tag then
    offset = col - #tag
    finish = col + #text:sub(col + 1):match("^[%w_.-]*")
    local prefix = bang .. tag
    for name, body in pairs(snippets.builtin) do
      if tagEnabled(name) and vim.startswith(name, prefix) and (bang == "!" or name:sub(1, 1) ~= "!") then
        -- The edit starts after @ or @!, so the filter must omit that prefix.
        add("@" .. name, body, true, name:sub(#bang + 1))
      end
    end
    local suffix = bang == "!" and "($1)$0" or "($1)\n  $0\n@end"
    for _, name in ipairs(edge.views(buf, true)) do
      if vim.startswith(name, tag) and not (tagEnabled(name) and snippets.builtin[name]) then
        add(name, name .. suffix, true)
      end
    end
    return items
  end

  local word = line:match("([%w_.-]+)$")
  if not word then
    return items
  end
  offset = col - #word
  local function suggest(group)
    for label, body in pairs(group) do
      if vim.startswith(label, word) and tagEnabled(label) then
        add(label, body, true)
      end
    end
  end

  if isEdge and line:match("^%s*[%w_-]+$") then
    suggest(snippets.directives)
    for name, body in pairs(snippets.builtin) do
      if tagEnabled(name) and not snippets.directives[name] and vim.startswith(name, word) then
        add(name, "@" .. body, true)
      end
    end
  end
  if isEdge and adonis then
    suggest(snippets.adonis)
  end
  if isEdge or (ft == "javascript" and edge.hasViews(buf)) then
    suggest(adonis and snippets.helpers or snippets.edgeHelpers)
  end
  return items
end

return M
