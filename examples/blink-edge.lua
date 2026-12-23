-- Optional LazyVim override for the duplicate @debugger in friendly-snippets.
return {
  {
    "saghen/blink.cmp",
    opts = {
      sources = {
        providers = {
          snippets = {
            transform_items = function(ctx, items)
              if vim.bo[ctx.bufnr].filetype ~= "edge" or not vim.b[ctx.bufnr].edgejs_client then
                return items
              end
              return vim.tbl_filter(function(item)
                return item.label ~= "@debugger" or item.insertText ~= "@debugger"
              end, items)
            end,
          },
        },
      },
    },
  },
}
