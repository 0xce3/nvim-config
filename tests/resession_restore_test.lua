-- Run with: nvim --headless -u NONE -i NONE -l tests/resession_restore_test.lua
local config_root = vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)))
dofile(config_root .. "/lua/plugins/resession.lua")[1].init()

local function restore()
  local done = false
  vim.api.nvim_exec_autocmds("User", { pattern = "ResessionLoadPost" })
  vim.schedule(function() done = true end)
  assert(vim.wait(1000, function() return done end), "restore callback did not run")
end

local empty = vim.api.nvim_get_current_buf()
vim.t.bufs = { empty } -- AstroCore can restore the placeholder's ID without listing it.
vim.bo.buflisted = false
restore()
assert(vim.api.nvim_get_current_buf() == empty, "no file should be opened without restored buffers")
assert(vim.bo.buflisted and vim.deep_equal(vim.t.bufs, { empty }), "the empty buffer should appear as Untitled")

local path = vim.fn.tempname()
vim.fn.writefile({ "restored file contents" }, path)
local missing = vim.fn.bufadd(path .. ".missing")
local file = vim.fn.bufadd(path)
vim.bo[missing].buflisted = true
vim.bo[file].buflisted = true
vim.t.bufs = { missing, file }

vim.bo.modified = true
restore()
assert(vim.api.nvim_get_current_buf() == empty and vim.bo.modified, "modified buffer must remain active")
vim.bo.modified = false

restore()
assert(vim.api.nvim_get_current_buf() == file, "the restored file should replace the empty window")
assert(vim.fn.getline(1) == "restored file contents", "the restored file should be loaded")

vim.t.bufs = { missing }
restore()
assert(vim.api.nvim_get_current_buf() == file, "an already active file must remain open")
vim.fn.delete(path)
print("resession_restore_test.lua: ok")
