vim.env.NVIM_TMUX_SESSION = "test"

local calls = 0
vim.fn.systemlist = function()
  calls = calls + 1
  if calls == 1 then return { "1\tnvim\t0", "2\ttasks\t1" } end
  return { "1\tnvim\t1", "2\ttasks\t0" }
end
package.loaded["config.terminal"] = { task_status = function() end, is_task_running = function() return false end }
package.loaded["config.pytest"] = { status = function() end, is_running = function() return false end }
package.loaded["astroui.status"] = {
  hl = { get_attributes = function() return {} end },
  component = {
    file_info = function() return {} end,
    lsp = function() return {} end,
    builder = function(value) return value end,
  },
}

local opts = { statusline = { {}, {}, {}, {}, {}, {}, {}, {}, {} } }
dofile(vim.fn.stdpath("config") .. "/lua/plugins/statusline.lua")[1].opts(nil, opts)
local render = opts.statusline[8][1].provider
assert(render():find("● 2:tasks", 1, true))
vim.api.nvim_exec_autocmds("FocusGained", {})
assert(render():find("● 1:nvim", 1, true), "window cache was not refreshed on focus")
assert(calls == 2)
