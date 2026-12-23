local M = {}
local ns = vim.api.nvim_create_namespace("edgejs")
local group = vim.api.nvim_create_augroup("edgejs_diagnostics", {})
local script = vim.api.nvim_get_runtime_file("scripts/edgejs-diagnostics.mjs", false)[1]
local projects, buffers = {}, {}
local requestId = 0

local function publish(project, line)
  local ok, response = pcall(vim.json.decode, line)
  if not ok or type(response) ~= "table" then
    return
  end
  local buf = response.buf
  local state = buffers[buf]
  if
    not state
    or state.project ~= project
    or response.id ~= state.id
    or state.tick ~= vim.api.nvim_buf_get_changedtick(buf)
  then
    return
  end

  local err = response.diagnostic
  if not err then
    vim.diagnostic.reset(ns, buf)
    return
  end
  if
    type(err) ~= "table"
    or type(err.line) ~= "number"
    or type(err.col) ~= "number"
    or type(err.message) ~= "string"
    or type(err.code) ~= "string"
  then
    return
  end
  local row = err.line - 1
  if row < 0 or row >= vim.api.nvim_buf_line_count(buf) or row % 1 ~= 0 or err.col < 0 or err.col % 1 ~= 0 then
    return
  end
  local text = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1]
  vim.diagnostic.set(ns, buf, {
    {
      lnum = row,
      col = vim.str_byteindex(text, "utf-16", err.col, false),
      message = err.message,
      code = err.code,
      source = "edge.js",
      severity = vim.diagnostic.severity.ERROR,
    },
  })
end

local function unavailable(project)
  project.unavailable = true
  vim.notify("Edge diagnostics unavailable in " .. project.root .. ". Check Node.js and edge.js.", vim.log.levels.WARN)
end

local function start(project)
  if vim.fn.executable("node") == 0 then
    unavailable(project)
    return
  end
  local partial = ""
  local ok, job = pcall(vim.fn.jobstart, { "node", script }, {
    cwd = project.root,
    on_stdout = function(id, data)
      if project.job ~= id then
        return
      end
      -- A callback can contain partial lines or several JSON responses.
      data[1] = partial .. data[1]
      partial = data[#data]
      for i = 1, #data - 1 do
        publish(project, data[i])
      end
    end,
    on_exit = function(id, code)
      if project.job ~= id then
        return
      end
      project.job = nil
      for buf in pairs(project.buffers) do
        vim.diagnostic.reset(ns, buf)
      end
      if code == 2 then
        unavailable(project)
      end
    end,
  })
  if not ok or job <= 0 then
    unavailable(project)
  else
    project.job = job
  end
end

local function cancel(state)
  if state.timer then
    vim.fn.timer_stop(state.timer)
    state.timer = nil
  end
end

local function check(buf)
  local state = buffers[buf]
  cancel(state)
  local project = state.project
  if project.unavailable then
    return
  end
  if not project.job then
    start(project)
  end
  if not project.job then
    return
  end
  requestId = requestId + 1
  state.id = requestId
  state.tick = vim.api.nvim_buf_get_changedtick(buf)
  local request = vim.json.encode({
    id = requestId,
    buf = buf,
    path = vim.api.nvim_buf_get_name(buf),
    text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n"),
  })
  -- The process can exit between checking its handle and writing the request.
  if not pcall(vim.fn.chansend, project.job, request .. "\n") then
    vim.diagnostic.reset(ns, buf)
  end
end

local function detach(buf)
  local state = buffers[buf]
  if not state then
    return
  end
  cancel(state)
  vim.diagnostic.reset(ns, buf)
  buffers[buf] = nil
  local project = state.project
  project.buffers[buf] = nil
  if not next(project.buffers) then
    projects[project.root] = nil
    if project.job then
      vim.fn.jobstop(project.job)
      project.job = nil
    end
  end
end

local function stop()
  for buf in pairs(buffers) do
    detach(buf)
  end
end

function M.setup(enabled, root)
  vim.api.nvim_clear_autocmds({ group = group })
  stop()
  if not enabled then
    return
  end

  local function attach(buf)
    if vim.bo[buf].filetype ~= "edge" or vim.bo[buf].buftype ~= "" or vim.api.nvim_buf_get_name(buf) == "" then
      detach(buf)
      return
    end
    local base = root(buf)
    if buffers[buf] and buffers[buf].project.root ~= base then
      detach(buf)
    end
    if not buffers[buf] then
      local project = projects[base] or { root = base, buffers = {} }
      projects[base] = project
      project.buffers[buf] = true
      buffers[buf] = { project = project }
    end
    -- FileType can run before Neovim finishes updating changedtick.
    local state = buffers[buf]
    if not state.scheduled then
      state.scheduled = true
      vim.schedule(function()
        if buffers[buf] == state then
          state.scheduled = nil
          check(buf)
        end
      end)
    end
  end

  vim.api.nvim_create_autocmd({ "FileType", "BufFilePost", "BufWritePost" }, {
    group = group,
    callback = function(event)
      attach(event.buf)
    end,
  })
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI", "TextChangedP" }, {
    group = group,
    callback = function(event)
      local buf = event.buf
      local state = buffers[buf]
      if not state or state.tick == vim.api.nvim_buf_get_changedtick(buf) then
        return
      end
      cancel(state)
      state.timer = vim.fn.timer_start(400, function(id)
        if state.timer == id then
          state.timer = nil
          check(buf)
        end
      end)
    end,
  })
  vim.api.nvim_create_autocmd("BufUnload", {
    group = group,
    callback = function(event)
      detach(event.buf)
    end,
  })
  vim.api.nvim_create_autocmd("VimLeavePre", { group = group, callback = stop })
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then
      attach(buf)
    end
  end
end

return M
