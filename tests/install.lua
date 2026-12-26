local h = require("tests.helpers")
local eq = h.eq
local parser = require("edgejs.parser")
local system, uname, arch = vim.system, vim.uv.os_uname, jit.arch
local stdpath = vim.fn.stdpath
local dir = vim.fs.joinpath(h.tmp, "site", "parser")
local path = vim.fs.joinpath(dir, "edge.so")
vim.fn.mkdir(dir, "p")
vim.fn.writefile({ "previous" }, path)

local url, source, hash
local loads = 0
local function completed(result)
  return { wait = function() return result end }
end

local function test()
  local function testPath(name)
    return name == "data" and h.tmp or stdpath(name)
  end
  local function download(cmd, opts)
    if cmd[1] == vim.v.progpath then
      loads = loads + 1
      return system(cmd, opts)
    end
    if cmd[1] ~= "curl" then
      return (hash or system)(cmd, opts)
    end
    url = cmd[#cmd]
    local output = cmd[#cmd - 1]
    if source then
      assert(vim.uv.fs_copyfile(source, output))
    else
      vim.fn.writefile({ "partial download" }, output)
    end
    return completed({ code = source and 0 or 22, stderr = "download failed" })
  end

  vim.fn.stdpath, vim.system = testPath, download
  for os, platform in pairs({ Linux = "linux", Darwin = "macos", Windows_NT = "windows" }) do
    vim.uv.os_uname = function()
      return { sysname = os, machine = "arm64" }
    end
    for _, cpu in ipairs({ "x64", "arm64" }) do
      source = nil
      jit.arch = cpu
      local ok, err = pcall(vim.api.nvim_command, "EdgeInstall")
      eq(false, ok, "failed download")
      assert(tostring(err):find("download failed", 1, true), err)
      local asset = ("edge-%s-%s.so"):format(platform, cpu)
      eq("https://github.com/gquittet/tree-sitter-edge/releases/download/" .. parser.version .. "/" .. asset, url, asset)

      source = h.fixture("invalid.so", { "invalid parser" })
      hash = function(cmd, opts)
        local tools = { linux = "sha256sum", macos = "shasum", windows = "powershell.exe" }
        eq(tools[platform], cmd[1], "platform hash tool")
        eq(1, vim.fn.filereadable(opts.cwd .. "/edge.so"), "hash downloaded file")
        local digest = parser.checksums[asset]
        eq(64, #digest, "SHA-256 length")
        local output = platform == "windows" and digest:upper() .. "\r\n" or digest .. "  edge.so\n"
        return completed({ code = 0, stdout = output })
      end
      ok, err = pcall(vim.api.nvim_command, "EdgeInstall")
      eq(false, ok, "invalid parser rejected after matching checksum")
      assert(tostring(err):find("invalid parser", 1, true), err)
    end
  end

  url = nil
  jit.arch = "x86"
  eq(false, pcall(vim.api.nvim_command, "EdgeInstall"), "unsupported architecture")
  eq(nil, url, "no download on unsupported architecture")
  vim.uv.os_uname, jit.arch = uname, arch

  eq(6, loads, "check ABI for each matching checksum")
  local function reject(message)
    local ok, err = pcall(vim.api.nvim_command, "EdgeInstall")
    eq(false, ok, message)
    assert(tostring(err):find(message, 1, true), err)
    eq(6, loads, "never load an unverified parser")
    eq({ "previous" }, vim.fn.readfile(path), "preserve installed parser on failure")
    eq({ "edge.so" }, vim.fn.readdir(dir), "clean up temporary downloads")
  end
  hash = function()
    error("hash tool unavailable")
  end
  reject("hash tool unavailable")
  hash = function()
    return completed({ code = 1, stderr = "read error" })
  end
  reject("cannot compute SHA-256")
  hash = nil
  reject("SHA-256 mismatch")

  source = vim.api.nvim_get_runtime_file("parser/edge.so", false)[1]
  if source then
    hash = function()
      local digest = assert(parser.checksums[url:match("[^/]+$")])
      return completed({ code = 0, stdout = digest })
    end
    vim.cmd("EdgeInstall")
    eq(vim.fn.readfile(source, "b"), vim.fn.readfile(path, "b"), "install the downloaded parser")
  end
end

local ok, err = xpcall(test, debug.traceback)
vim.system, vim.uv.os_uname, jit.arch = system, uname, arch
vim.fn.stdpath = stdpath
assert(ok, err)
