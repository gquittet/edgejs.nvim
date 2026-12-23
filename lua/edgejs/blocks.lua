local M = {}

M.names = {
  "if",
  "unless",
  "each",
  "component",
  "slot",
  "section",
  "pushTo",
  "pushOnceTo",
  "pushToTop",
  "pushOnceToTop",
  "can",
  "cannot",
  "flashMessage",
  "error",
  "errors",
  "inputError",
}

-- Folds may be evaluated before Vim has refreshed its syntax stack.
local comments = {}
local function inComment(lnum)
  local buf = vim.api.nvim_get_current_buf()
  if comments.buf ~= buf or comments.tick ~= vim.b.changedtick then
    comments = { buf = buf, tick = vim.b.changedtick }
  end
  if #comments < lnum - 1 then
    local inside = comments[#comments] or false
    for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, #comments, lnum - 1, false)) do
      local pos = 1
      while true do
        local first, last = line:find(inside and "--}}" or "{{--", pos, true)
        if not first then
          break
        end
        if inside or first == 1 or line:sub(first - 1, first - 1) ~= "@" then
          inside = not inside
        end
        pos = last + 1
      end
      table.insert(comments, inside)
    end
  end
  return comments[lnum - 1]
end

local function tag(lnum)
  local line = vim.fn.getline(lnum)
  local name = line:match("^%s*@([%w_.-]+)")
  if not name or inComment(lnum) then
    return
  end
  local closed = name:match("^end(.+)$")
  if name == "end" or (closed and vim.tbl_contains(M.names, closed)) then
    return "close"
  elseif name == "else" or name == "elseif" then
    return "branch"
  elseif vim.tbl_contains(M.names, name) or require("edgejs").component(0, name) then
    return "open"
  end
end

-- Only paired tags spanning multiple lines contribute to folding.
local html = {}
local function htmlFold(lnum)
  local buf = vim.api.nvim_get_current_buf()
  if html.buf == buf and html.tick == vim.b.changedtick then
    return html[lnum]
  end
  html = { buf = buf, tick = vim.b.changedtick }
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for i, line in ipairs(lines) do
    lines[i] = line:gsub('%b""', ""):gsub("%b''", "")
  end
  local function keepLines(comment)
    return (comment:gsub("[^\n]", ""))
  end
  local text = table.concat(lines, "\n"):gsub("<!%-%-.-%-%->", keepLines):gsub("{{%-%-.-%-%-}}", keepLines)
  local starts = {}
  local row, pos = 1, 1
  while true do
    local offset, _, slash, name, attrs = text:find("<(/?)([%a_][%w_:.-]*)([^<>]*)>", pos)
    if not offset then
      break
    end
    local _, count = text:sub(pos, offset - 1):gsub("\n", "")
    row, pos = row + count, offset + 1
    name = name:lower()
    local stack = starts[name] or {}
    if slash == "/" then
      local first = table.remove(stack)
      if first and first < row then
        html[first] = (html[first] or 0) + 1
        html[row] = (html[row] or 0) - 1
      end
    elseif not attrs:match("/%s*$") then
      table.insert(stack, row)
      starts[name] = stack
    end
  end
  return html[lnum]
end

function M.fold()
  local current = tag(vim.v.lnum)
  if current == "open" then
    return "a1"
  elseif current == "close" then
    return "s1"
  end
  local delta = htmlFold(vim.v.lnum) or 0
  if delta > 0 then
    return "a" .. delta
  elseif delta < 0 then
    return "s" .. -delta
  end
  return "="
end

local function blockRange(inner)
  vim.treesitter.get_parser(0, "edge"):parse()
  local node = vim.treesitter.get_node({ ignore_injections = true })
  while node do
    local closing = node:field("end")[1]
    if closing then
      local last = closing:start()
      if not inner then
        return node:start() + 1, last + 1
      end
      for child, field in node:iter_children() do
        if field == "body" or child:type() == "branch" then
          return child:start() + 1, last
        end
      end
      return
    end
    node = node:parent()
  end
end

function M.select(inner)
  local first, last = blockRange(inner)
  if vim.fn.mode() ~= "n" then
    vim.cmd.normal({ vim.keycode("<Esc>"), bang = true })
  end
  if not first or first > last then
    return
  end
  -- Closed folds would expand a linewise selection beyond its boundaries.
  vim.api.nvim_win_set_cursor(0, { first, 0 })
  vim.cmd("normal! zvV")
  vim.api.nvim_win_set_cursor(0, { last, 0 })
  vim.cmd("normal! zv")
end

function M.indent()
  local current = tag(vim.v.lnum)
  if current == "close" or current == "branch" then
    -- Align with the matching directive even when its body ends in HTML.
    local depth = 0
    for i = vim.v.lnum - 1, 1, -1 do
      local kind = tag(i)
      if kind == "open" then
        if depth == 0 then
          return vim.fn.indent(i)
        end
        depth = depth - 1
      elseif kind == "close" then
        depth = depth + 1
      end
    end
  end
  local previous = vim.fn.prevnonblank(vim.v.lnum - 1)
  local before = tag(previous)
  if before == "open" or before == "branch" then
    return vim.fn.indent(previous) + vim.fn.shiftwidth()
  end
  return vim.fn.HtmlIndent()
end

return M
