if vim.b.did_indent then
  return
end

vim.cmd("runtime! indent/html.vim")
vim.bo.indentexpr = "v:lua.require'edgejs.blocks'.indent()"
vim.opt_local.indentkeys:append({ "0=@end", "0=@else" })
