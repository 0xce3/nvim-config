-- Run with: nvim --headless -u NONE -i NONE -l tests/task_bridge_test.lua
local config_root = vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)))
package.path = config_root .. "/lua/?.lua;" .. package.path
vim.env.NVIM_TMUX_SESSION = "test"
package.loaded["config.tmux"] = { available = function() return false end }
local messages = {}
vim.notify = function(message) messages[#messages + 1] = message end

local terminal = require("config.terminal")
terminal.run("echo should-not-run", "Test")
assert(not terminal.is_task_running())
assert(terminal.task_status() == "failed")
assert(terminal.task_label() == "Test")
assert(#messages == 1 and messages[1]:find("not available", 1, true))
assert(vim.fn.bufnr("Task Terminal") == -1)

local available, pending = true, nil
package.loaded["config.tmux"] = {
  available = function() return available end,
  request = function(_, callback)
    callback(true, "/nonexistent/nvim-task")
    return true
  end,
}
vim.defer_fn = function(callback, delay)
  if delay == 250 then pending = callback end
end
terminal.run("echo test", "Test")
assert(terminal.is_task_running())
assert(pending)
available = false
pending()
assert(not terminal.is_task_running())
assert(terminal.task_status() == "failed")
