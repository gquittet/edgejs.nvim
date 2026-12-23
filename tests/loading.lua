local h = require("tests.helpers")
local eq, fixture = h.eq, h.fixture
local lazy = vim.fs.joinpath(vim.fn.stdpath("data"), "lazy", "lazy.nvim")
if vim.fn.isdirectory(lazy) == 0 then
  return false
end
fixture("lazy/package.json", { "{}" })
local html = fixture("lazy/index.html")
local page = fixture("lazy/resources/views/home.edge", { "<!DOCTYPE html>", "<html>@debugger</html>" })
for ext, ft in pairs({ edge = "edge", js = "javascript", ts = "typescript" }) do
  local file = ext == "edge" and page or fixture("lazy/app." .. ext, { "view.render('home')" })
  local cmd = { vim.v.progpath, "--clean", "-n", "--headless", "-l", "tests/lazy.lua", lazy, html, file, ft }
  local result = vim.system(cmd, { text = true, env = { XDG_CACHE_HOME = h.tmp } }):wait(10000)
  eq(0, result.code, ft .. " lazy loading: " .. result.stderr)
end

return true
