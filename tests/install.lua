local h = require("tests.helpers")
local eq = h.eq
local system, uname, arch = vim.system, vim.uv.os_uname, jit.arch
local stdpath = vim.fn.stdpath
local dir = vim.fs.joinpath(h.tmp, "site", "parser")
local path = vim.fs.joinpath(dir, "edge.so")
vim.fn.mkdir(dir, "p")
vim.fn.writefile({ "previous" }, path)

local url, source
local function test()
  local function testPath(name)
    return name == "data" and h.tmp or stdpath(name)
  end
  local function download(cmd, opts)
    if cmd[1] ~= "curl" then
      return system(cmd, opts)
    end
    url = cmd[#cmd]
    local output = cmd[#cmd - 1]
    if source then
      assert(vim.uv.fs_copyfile(source, output))
    else
      vim.fn.writefile({ "partial download" }, output)
    end
    return {
      wait = function()
        return { code = source and 0 or 22, stderr = "download failed" }
      end,
    }
  end

  vim.fn.stdpath, vim.system = testPath, download
  for os, platform in pairs({ Linux = "linux", Darwin = "macos", Windows_NT = "windows" }) do
    vim.uv.os_uname = function()
      return { sysname = os, machine = "arm64" }
    end
    for _, cpu in ipairs({ "x64", "arm64" }) do
      jit.arch = cpu
      local ok, err = pcall(vim.api.nvim_command, "EdgeInstall")
      eq(false, ok, "failed download")
      assert(tostring(err):find("download failed", 1, true), err)
      local asset = ("edge-%s-%s.so"):format(platform, cpu)
      eq("https://github.com/gquittet/tree-sitter-edge/releases/download/v0.2.1/" .. asset, url, asset)
    end
  end

  url = nil
  jit.arch = "x86"
  eq(false, pcall(vim.api.nvim_command, "EdgeInstall"), "unsupported architecture")
  eq(nil, url, "no download on unsupported architecture")
  vim.uv.os_uname, jit.arch = uname, arch

  source = h.fixture("invalid.so", { "invalid parser" })
  local ok, err = pcall(vim.api.nvim_command, "EdgeInstall")
  eq(false, ok, "invalid parser rejected")
  assert(tostring(err):find("invalid parser", 1, true), err)
  eq({ "previous" }, vim.fn.readfile(path), "preserve installed parser on failure")
  eq({ "edge.so" }, vim.fn.readdir(dir), "clean up temporary downloads")

  source = vim.api.nvim_get_runtime_file("parser/edge.so", false)[1]
  if source then
    vim.cmd("EdgeInstall")
    eq(vim.fn.readfile(source, "b"), vim.fn.readfile(path, "b"), "install the downloaded parser")
  end
end

local ok, err = xpcall(test, debug.traceback)
vim.system, vim.uv.os_uname, jit.arch = system, uname, arch
vim.fn.stdpath = stdpath
assert(ok, err)
