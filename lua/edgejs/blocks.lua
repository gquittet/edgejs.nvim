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

function M.fold()
  local current = tag(vim.v.lnum)
  if current == "open" then
    return "a1"
  elseif current == "close" then
    return "s1"
  end
  return "="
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
