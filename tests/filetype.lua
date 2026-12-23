local h = require("tests.helpers")
local eq, fixture, tmp = h.eq, h.fixture, h.tmp

local doc = fixture("doc/edgejs.txt", vim.fn.readfile("doc/edgejs.txt"))
vim.cmd.helptags(vim.fs.dirname(doc))
vim.opt.runtimepath:prepend(tmp)
vim.cmd.help("edgejs")
eq(doc, vim.api.nvim_buf_get_name(0), "native help")
vim.cmd.helpclose()
vim.opt.runtimepath:remove(tmp)
local spec = dofile("examples/lazyvim.lua")
eq(1, #spec, "single plugin spec")
local emmet = {
  servers = {
    emmet_language_server = {
      filetypes = { "html" },
      init_options = {
        includeLanguages = { vue = "html" },
      },
    },
  },
}
dofile("examples/emmet.lua")[1].opts(nil, emmet)
eq({ "html", "edge" }, emmet.servers.emmet_language_server.filetypes, "Emmet filetypes")
eq({ vue = "html", edge = "html" }, emmet.servers.emmet_language_server.init_options.includeLanguages, "Emmet aliases")

vim.cmd.edit(fixture("first.edge", { "<!DOCTYPE html>", "<html></html>" }))
eq("edge", vim.bo.filetype, "filetype")
eq("{{-- %s --}}", vim.bo.commentstring, "comments")
