local completion = require("edgejs.completion")

local M = {}

function M.eq(expected, actual, label)
  assert(
    vim.deep_equal(expected, actual),
    ("%s: expected %s, got %s"):format(label, vim.inspect(expected), vim.inspect(actual))
  )
end

function M.complete(line, col)
  local items = {}
  for _, item in ipairs(completion.items(0, 0, line, col or #line)) do
    local edit = item.textEdit
    items[item.label] = line:sub(1, edit.range.start.character)
      .. edit.newText
      .. line:sub(edit.range["end"].character + 1)
  end
  return items
end

function M.fixture(file, lines)
  local path = M.tmp .. "/" .. file
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile(lines or {}, path)
  return path
end

function M.getClient()
  local clients = vim.lsp.get_clients({ name = "edgejs", bufnr = 0 })
  M.eq(1, #clients, "one Edge client attached")
  return clients[1]
end

function M.request(client, buf, row, col)
  local response, err = client:request_sync("textDocument/completion", {
    textDocument = { uri = vim.uri_from_bufnr(buf) },
    position = { line = row, character = col },
  }, 1000, buf)
  assert(response, err)
  assert(not response.err, vim.inspect(response.err))
  M.eq(true, response.result.isIncomplete, "refresh suggestions while typing")
  M.eq({}, client.requests, "request completed")
  local items = {}
  for _, item in ipairs(response.result.items) do
    M.eq(nil, items[item.label], "unique LSP completion " .. item.label)
    items[item.label] = item
  end
  return items
end

function M.replace(lines)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.cmd("syntax sync fromstart")
end

return M
