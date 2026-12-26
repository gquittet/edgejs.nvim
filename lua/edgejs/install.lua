local parser = require("edgejs.parser")
local releases = "https://github.com/gquittet/tree-sitter-edge/releases/download/"
local platforms = { Linux = "linux", Darwin = "macos", Windows_NT = "windows" }
local hash_commands = {
  linux = { "sha256sum", "edge.so" },
  macos = { "shasum", "-a", "256", "edge.so" },
  windows = {
    "powershell.exe",
    "-NoProfile",
    "-NonInteractive",
    "-Command",
    "(Get-FileHash -LiteralPath edge.so -Algorithm SHA256 -ErrorAction Stop).Hash",
  },
}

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
  local expected = assert(parser.checksums[asset], "EdgeInstall: missing SHA-256 for " .. asset)
  local url = releases .. parser.version .. "/" .. asset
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

    local hash = vim.system(hash_commands[platform], { cwd = temp }):wait()
    if hash.code ~= 0 then
      error("cannot compute SHA-256 for " .. asset .. ": " .. vim.trim(hash.stderr))
    end
    if hash.stdout:lower():match("^%S+") ~= expected then
      error("SHA-256 mismatch for " .. asset)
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
  print("Installed " .. asset .. " " .. parser.version .. ". Restart Neovim to use it.")
end
