local M = {}
local index
local completionEnabled = true
local disks = { default = "resources/views" }

function M.refresh()
  index = nil
end

local adonisFiles = { "adonisrc.ts", "adonisrc.js", ".adonisrc.json" }
local markers = vim.list_extend(vim.list_extend({}, adonisFiles), { "package.json", ".git" })

local function projectRoot(buf)
  -- A single priority group lets a nested package win over the parent app.
  return vim.fs.root(buf, { markers })
end

local function root(buf)
  return projectRoot(buf) or vim.fs.root(buf, "resources") or vim.fn.getcwd()
end

function M.setup(opts)
  M.refresh()
  opts = opts or {}
  disks = vim.tbl_extend("force", { default = "resources/views" }, opts.disks or {})
  completionEnabled = (opts.completion or {}).enabled ~= false
  if not completionEnabled then
    for _, client in ipairs(vim.lsp.get_clients({ name = "edgejs" })) do
      client:stop()
    end
  end
  local enabled = (opts.diagnostics or {}).enabled == true
  if enabled or package.loaded["edgejs.diagnostics"] then
    require("edgejs.diagnostics").setup(enabled, root)
  end
end

local manifest
local function dependsOnAdonis(path)
  local stat = vim.uv.fs_stat(path)
  if not stat or stat.type ~= "file" then
    return false
  end
  if manifest and manifest.path == path and vim.deep_equal(manifest.mtime, stat.mtime) then
    return manifest.adonis
  end
  local ok, pkg = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
  end)
  local found = false
  if ok and type(pkg) == "table" then
    for _, field in ipairs({ "dependencies", "devDependencies" }) do
      if type(vim.tbl_get(pkg, field, "@adonisjs/core")) == "string" then
        found = true
        break
      end
    end
  end
  manifest = { path = path, mtime = stat.mtime, adonis = found }
  return found
end

function M.isAdonis(buf)
  local base = projectRoot(buf)
  if not base then
    return false
  end
  for _, file in ipairs(adonisFiles) do
    if vim.fn.filereadable(vim.fs.joinpath(base, file)) == 1 then
      return true
    end
  end
  return dependsOnAdonis(vim.fs.joinpath(base, "package.json"))
end

-- Component tags follow edge-vscode's camelCase path segments.
local function componentName(path)
  local parts = {}
  for part in path:gmatch("[^/]+") do
    part = part:gsub("(%u)(%u%l)", "%1 %2"):gsub("(%l)(%u)", "%1 %2"):lower()
    table.insert(parts, (part:gsub("[^%w]+(%w)", string.upper)))
  end
  return (table.concat(parts, "."):gsub("%.index$", ""))
end

local function diskPath(base, dir)
  if dir:sub(1, 1) == "@" then
    dir = "node_modules/" .. dir
  end
  return vim.fs.joinpath(base, dir)
end

function M.hasViews(buf)
  local base = root(buf)
  for _, dir in pairs(disks) do
    if vim.fn.isdirectory(diskPath(base, dir)) == 1 then
      return true
    end
  end
  return false
end

function M.attach(buf)
  local ft = vim.bo[buf].filetype
  local controller = ft == "javascript" or ft == "typescript"
  if
    completionEnabled
    and vim.bo[buf].buftype == ""
    and (ft == "edge" or (controller and (M.hasViews(buf) or M.isAdonis(buf))))
  then
    require("edgejs.lsp").start(buf)
  elseif vim.b[buf].edgejs_client then
    vim.lsp.buf_detach_client(buf, vim.b[buf].edgejs_client)
  end
end

local function templates(buf)
  local base = root(buf)
  if index and index.base == base then
    return index
  end
  local result = { base = base, views = {}, components = {} }
  for disk, dir in pairs(disks) do
    local path = diskPath(base, dir)
    local viewPrefix = disk == "default" and "" or disk .. "::"
    local tagPrefix = disk == "default" and "" or disk .. "."
    for file, kind in vim.fs.dir(path, { depth = math.huge }) do
      if kind == "file" and file:lower():match("%.edge$") then
        local name = file:sub(1, -6)
        local full = vim.fs.joinpath(path, file)
        result.views[viewPrefix .. name] = full
        local component = name:match("^components/(.+)$")
        if component then
          local tag = tagPrefix .. componentName(component)
          if not result.components[tag] or not component:match("/index$") then
            result.components[tag] = full
          end
        end
      end
    end
  end
  -- Share the index while typing. Refresh external changes on the next lookup.
  index = result
  vim.defer_fn(function()
    if index == result then
      M.refresh()
    end
  end, 1000)
  return result
end

function M.normalize(name)
  return (name:gsub([=[[%s'"]]=], ""):gsub("^default::", ""):gsub("%.", "/"))
end

function M.resolve(buf, reference, shorthand)
  local files = templates(buf)
  if shorthand then
    return files.components[reference]
  end
  local name = reference:gsub("^default::", ""):gsub("%.edge$", "")
  return files.views[name] or files.views[M.normalize(name)]
end

local adonisTags = {
  "dd",
  "dump",
  "can",
  "cannot",
  "flashMessage",
  "error",
  "errors",
  "inputError",
  "vite",
  "viteReactRefresh",
  "inertia",
  "inertiaHead",
  "entryPointScripts",
  "entryPointStyles",
}

function M.isAdonisTag(name)
  return vim.tbl_contains(adonisTags, (name:gsub("^end", "")))
end

function M.component(buf, name)
  if not require("edgejs.snippets").builtin[name] or (M.isAdonisTag(name) and not M.isAdonis(buf)) then
    return M.resolve(buf, name, true)
  end
end

function M.views(buf, shorthand)
  local files = templates(buf)
  return vim.tbl_keys(shorthand and files.components or files.views)
end

-- Find the second argument without mistaking nested calls for the separator.
local function afterCondition(args)
  local depth, quote, escape = 0, nil, false
  for i = 1, #args do
    local c = args:sub(i, i)
    if quote then
      if escape then
        escape = false
      elseif c == "\\" then
        escape = true
      elseif c == quote then
        quote = nil
      end
    elseif c:match([=[['"`]]=]) then
      quote = c
    elseif c:match("[({%[]") then
      depth = depth + 1
    elseif c:match("[)}%]]") then
      depth = depth - 1
    elseif c == "," and depth == 0 then
      return args:sub(i + 1)
    end
  end
  return ""
end

-- Keep the byte offset so completion replaces only the reference.
function M.reference(line)
  local tag, args = line:match("^%s*@!?([%w_.-]+)%s*%((.*)$")
  if tag == "includeIf" then
    args = afterCondition(args)
  elseif tag ~= "include" and tag ~= "component" and tag ~= "layout" then
    return
  end
  local quote, start, value = args:match([=[^%s*(['"])()([^'"]*)]=])
  if start then
    return value, #line - #args + start - 1, args:sub(start + #value, start + #value), quote
  end
end

-- Restrict controller links to the first argument of the supported render calls.
function M.controller(line, cursor)
  if line:match("^%s*//") or line:match("^%s*/%*") then
    return
  end
  for first, receiver, method, quote, start, name, closing in
    line:gmatch([=[()([%w_$]+)%.(render%a*)%s*%(%s*(['"])()([^'"]*)(['"]?)]=])
  do
    if
      (receiver:match("^[Vv]iew$") or receiver:match("^[Ee]dge$"))
      and (method == "render" or method == "renderSync")
      and (not cursor or (cursor >= first - 1 and cursor <= start + #name))
      and (closing == "" or (closing == quote and line:sub(start + #name + 1):match("^%s*[,)]")))
    then
      return name, start - 1, closing, quote
    end
  end
end

function M.jump()
  local line = vim.api.nvim_get_current_line()
  local isEdge = vim.bo.filetype == "edge"
  local parse = isEdge and M.reference or M.controller
  local name, _, closing, quote = parse(line, vim.fn.col(".") - 1)
  local path
  if name and closing == quote then
    path = M.resolve(0, name, false)
  elseif isEdge and not name then
    local tag = line:match("^%s*@!?([%w_.-]+)%s*%(")
    if tag then
      path = M.component(0, tag)
    end
  end
  if path then
    vim.cmd.edit(vim.fn.fnameescape(path))
  elseif name then
    vim.notify("Edge view not found: " .. name, vim.log.levels.WARN)
  else
    vim.cmd("normal! " .. vim.v.count1 .. "gf")
  end
end

return M
