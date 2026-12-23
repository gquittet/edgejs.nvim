local version = "v0.1.0"
local releases = "https://github.com/gquittet/tree-sitter-edge/releases/download/"
local platforms = { Linux = "linux", Darwin = "macos", Windows_NT = "windows" }

return function()
  local system = vim.uv.os_uname()
  local platform = platforms[system.sysname]
  -- Use the architecture of Neovim itself, including under emulation.
  local arch = jit and jit.arch or system.machine
  if arch == "x86_64" or arch == "AMD64" then
    arch = "x64"
  elseif arch == "aarch64" then
    arch = "arm64"
  end
  if not platform or (arch ~= "x64" and arch ~= "arm64") then
    error("EdgeInstall: unsupported platform " .. system.sysname .. " " .. arch)
  end

  local asset = ("edge-%s-%s.so"):format(platform, arch)
  local url = releases .. version .. "/" .. asset
  local dir = vim.fs.joinpath(vim.fn.stdpath("data"), "site", "parser")
  vim.fn.mkdir(dir, "p")
  local path = vim.fs.joinpath(dir, "edge.so")
  local temp = assert(vim.uv.fs_mkdtemp(vim.fs.joinpath(dir, ".edge-XXXXXX")))
  local file = vim.fs.joinpath(temp, "edge.so")

  local ok, err = pcall(function()
    local download = vim
      .system({
        "curl",
        "--disable",
        "--proto",
        "=https",
        "--fail",
        "--silent",
        "--show-error",
        "--location",
        "--max-time",
        "30",
        "--output",
        file,
        url,
      })
      :wait()
    if download.code ~= 0 then
      error(url .. ": " .. vim.trim(download.stderr))
    end

    -- Check the ABI in a fresh process, even if this session already loaded Edge.
    local check = vim
      .system({ vim.v.progpath, "--clean", "-n", "--headless", "-l", "-", file }, {
        stdin = [[assert(vim.treesitter.language.add("edge", { path = arg[1] }))]],
      })
      :wait()
    if check.code ~= 0 then
      error("invalid parser: " .. vim.trim(check.stderr))
    end
    assert(vim.uv.fs_rename(file, path))
  end)
  vim.fn.delete(temp, "rf")
  if not ok then
    error("EdgeInstall: " .. err)
  end
  print("Installed " .. asset .. " " .. version .. ". Restart Neovim to use it.")
end
