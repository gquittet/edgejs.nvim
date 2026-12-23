local M = {}

local function complete(params)
  local buf = vim.uri_to_bufnr(params.textDocument.uri)
  local row = params.position.line
  if not vim.api.nvim_buf_is_loaded(buf) then
    return
  end
  local text = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1]
  if not text then
    return
  end

  local col = vim.str_byteindex(text, "utf-16", params.position.character, false)
  local items = require("edgejs.completion").items(buf, row, text, col)
  for _, item in ipairs(items) do
    local range = item.textEdit.range
    if range["end"].character > col then
      item.data = { suffix = text:sub(col + 1, range["end"].character) }
    end
    range.start.character = vim.str_utfindex(text, "utf-16", range.start.character)
    range["end"].character = vim.str_utfindex(text, "utf-16", range["end"].character)
  end
  return { isIncomplete = true, items = items }
end

---@param dispatchers vim.lsp.rpc.Dispatchers
---@return vim.lsp.rpc.PublicClient
local function server(dispatchers)
  local closing, id = false, 0
  local function terminate()
    if closing then
      return
    end
    closing = true
    dispatchers.on_exit(0, 0)
  end

  return {
    request = function(method, params, reply, done)
      if closing then
        return false
      end
      id = id + 1
      local requestId = id
      if method == "initialize" then
        reply(nil, {
          capabilities = {
            positionEncoding = "utf-16",
            completionProvider = { triggerCharacters = { "@", "!", "'", '"', "/", ":", "." } },
          },
        })
      elseif method == "textDocument/completion" then
        -- Omnifunc runs under textlock. Deliver the result after it returns.
        local result = complete(params)
        vim.schedule(function()
          if done then
            done(requestId)
          end
          if not closing then
            reply(nil, result)
          end
        end)
        return true, requestId
      elseif method == "shutdown" then
        reply(nil, nil)
      else
        reply({ code = vim.lsp.protocol.ErrorCodes.MethodNotFound, message = method }, nil)
      end
      if done then
        done(requestId)
      end
      return true, requestId
    end,
    notify = function(method)
      if method == "exit" then
        terminate()
      end
      return true
    end,
    is_closing = function()
      return closing
    end,
    terminate = terminate,
  }
end

-- Native completion replaces only the prefix. Remove the remaining text
-- before Neovim expands snippets on CompleteDone.
local function removeSuffix(bufnr, clientId)
  local lsp = vim.tbl_get(vim.v.completed_item, "user_data", "nvim", "lsp")
  if not lsp or lsp.client_id ~= clientId then
    return
  end
  local suffix = vim.tbl_get(lsp, "completion_item", "data", "suffix")
  if not suffix then
    return
  end
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  if vim.api.nvim_get_current_line():sub(col + 1, col + #suffix) == suffix then
    vim.api.nvim_buf_set_text(bufnr, row - 1, col, row - 1, col + #suffix, {})
  end
end

function M.start(buf)
  vim.lsp.start({
    name = "edgejs",
    cmd = server,
    on_attach = function(client, bufnr)
      vim.b[bufnr].edgejs_client = client.id
      local suffixAutocmd = vim.api.nvim_create_autocmd("CompleteDonePre", {
        buffer = bufnr,
        callback = function()
          removeSuffix(bufnr, client.id)
        end,
      })
      vim.lsp.completion.enable(true, client.id, bufnr)
      vim.api.nvim_create_autocmd("LspDetach", {
        buffer = bufnr,
        callback = function(event)
          if event.data.client_id == client.id then
            vim.api.nvim_del_autocmd(suffixAutocmd)
            vim.b[bufnr].edgejs_client = nil
            vim.lsp.completion.enable(false, client.id, bufnr)
            return true
          end
        end,
      })
    end,
  }, {
    bufnr = buf,
    reuse_client = function(client, config)
      return client.name == config.name and not client:is_stopped()
    end,
  })
end

return M
