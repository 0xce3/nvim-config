-- Run with: nvim --headless -u NONE -i NONE -l tests/mark_navigation_test.lua
local config_root = vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)))
vim.g.mapleader = " "
package.loaded["config.clangd_config"] = { ensure = function() end }
package.loaded["config.skeleton"] = { setup = function() end }
dofile(config_root .. "/lua/polish.lua")

assert(vim.fn.maparg(" mm", "n") == "ma", "Space m m must set mark a")
assert(vim.fn.maparg(" mj", "n") == "`a", "Space m j must jump to mark a")
vim.api.nvim_buf_set_lines(0, 0, -1, false, { "first line", "  remembered position", "last line" })
local buffer = vim.api.nvim_get_current_buf()
local tick = vim.api.nvim_buf_get_changedtick(buffer)
local position = { 2, 9 }
vim.api.nvim_win_set_cursor(0, position)
vim.cmd.normal({ args = { " mm" } })
assert(vim.deep_equal(vim.api.nvim_buf_get_mark(0, "a"), position), "marker must retain line and column")
assert(vim.deep_equal(vim.api.nvim_win_get_cursor(0), position), "setting a marker must not move the cursor")

-- Mark navigation must bypass which-key's quote/backtick trigger mappings.
vim.keymap.set("n", "`", function() error("backtick mapping must not intercept the jump") end, { buffer = true })
vim.cmd.normal({ args = { "gg" }, bang = true })
vim.cmd.normal({ args = { " mj" } })
assert(vim.deep_equal(vim.api.nvim_win_get_cursor(0), position), "jump must restore the exact column")

-- Remembering another position replaces the same bookmark.
position = { 3, 4 }
vim.api.nvim_win_set_cursor(0, position)
vim.cmd.normal({ args = { " mm" } })
vim.cmd.normal({ args = { "gg" }, bang = true })
vim.cmd.normal({ args = { " mj" } })
assert(vim.deep_equal(vim.api.nvim_win_get_cursor(0), position), "jump must use the updated marker")
assert(vim.api.nvim_get_current_buf() == buffer, "current buffer must not change")
assert(vim.api.nvim_buf_get_changedtick(buffer) == tick, "navigation must not change text")
assert(vim.bo.modified, "unsaved edits must remain unsaved")
print("mark_navigation_test.lua: ok")
