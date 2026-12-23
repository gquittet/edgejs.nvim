if vim.b.did_ftplugin then
  return
end

vim.cmd("runtime! ftplugin/html.vim")
vim.bo.commentstring = "{{-- %s --}}"
local foldexpr = "v:lua.require'edgejs.blocks'.fold()"
vim.opt_local.foldexpr = foldexpr
vim.opt_local.foldmethod = "expr"
vim.keymap.set("n", "gf", require("edgejs").jump, { buffer = true, desc = "Open Edge view" })
vim.b.undo_ftplugin = vim.b.undo_ftplugin .. " | setlocal foldexpr< foldmethod< | silent! nunmap <buffer> gf"

-- Neovim can keep the parent fold level for lines added in insert mode.
local refresh = vim.api.nvim_create_autocmd("InsertLeave", {
  buffer = 0,
  callback = function()
    if vim.wo.foldmethod == "expr" and vim.wo.foldexpr == foldexpr then
      vim.opt_local.foldexpr = foldexpr
    end
  end,
})
vim.b.undo_ftplugin = vim.b.undo_ftplugin .. " | call nvim_del_autocmd(" .. refresh .. ")"

if not vim.b.ts_highlight and pcall(vim.treesitter.start, 0, "edge") then
  -- HTML indentation and tag pairing still use the Vim syntax stack.
  vim.bo.syntax = "edge"
  vim.b.undo_ftplugin = vim.b.undo_ftplugin .. " | execute 'lua vim.treesitter.stop()'"
end

if vim.b.ts_highlight then
  for _, mode in ipairs({ "o", "x" }) do
    for key, desc in pairs({ ao = "Around Edge block", io = "Inside Edge block" }) do
      if vim.fn.maparg(key, mode) == "" then
        vim.keymap.set(mode, key, function()
          require("edgejs.blocks").select(key == "io")
        end, { buffer = true, desc = desc })
        vim.b.undo_ftplugin = vim.b.undo_ftplugin
          .. (" | silent! call nvim_buf_del_keymap(0, '%s', '%s')"):format(mode, key)
      end
    end
  end
end

local function insert(key, action)
  if vim.fn.maparg(key, "i") ~= "" then
    return
  end
  vim.keymap.set("i", key, function()
    local line = vim.api.nvim_get_current_line()
    local col = vim.fn.col(".") - 1
    local keys = action(line:sub(1, col), line:sub(col + 1)) or key
    vim.api.nvim_feedkeys(vim.keycode(keys), "in", false)
  end, { buffer = true })
  vim.b.undo_ftplugin = vim.b.undo_ftplugin .. " | silent! iunmap <buffer> " .. key
end

local void = vim.split("area base br col embed hr img input keygen link menuitem meta param source track wbr", " ")
insert(">", function(before, after)
  local tag, attrs = before:match("<([%a_][%w_:.-]*)([^<>]*)$")
  if not tag or vim.tbl_contains(void, tag:lower()) or after:match("%S") or attrs:match("/%s*$") then
    return
  end
  if attrs ~= "" and not attrs:match("^%s") then
    return
  end
  local rest = attrs:gsub('%b""', ""):gsub("%b''", "")
  if rest:find([=[['"]]=]) then
    return
  end
  local group = vim.fn.synIDattr(vim.fn.synID(vim.fn.line("."), #before - #attrs, 1), "name")
  if not group:match("^htmlTag") then
    return
  end
  local close = "</" .. tag .. ">"
  return ">" .. close .. string.rep("<Left>", #close)
end)

insert("<CR>", function(before, after)
  local tag = before:match("<([%a_][%w_:.-]*)[^<>]*>$")
  if tag and not vim.tbl_contains(void, tag:lower()) and vim.startswith(after, "</" .. tag .. ">") then
    return "<CR><Esc>O"
  end
end)

insert("-", function(before, after)
  if vim.endswith(before, "{{-") and (after == "" or vim.startswith(after, "}}")) then
    return after == "" and "---}}<Left><Left><Left><Left>" or "---<Left><Left>"
  end
end)
