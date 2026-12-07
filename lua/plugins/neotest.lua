local legacy = dofile(vim.fn.stdpath("config") .. "/lua/legacy_plugins/neotest.lua")

-- System tests run in tmux window 5 (config.pytest) instead of neotest.
local pytest_keys = {
  -- <leader>tn is "tmux next window" (config/keymaps.lua); drop neotest's
  -- shadowed mapping and run the test at the cursor via <leader>tc.
  ["<leader>tn"] = false,
  ["<leader>tc"] = { function() require("config.pytest").run_nearest() end, desc = "Run test at cursor (tmux)" },
  ["<leader>tf"] = { function() require("config.pytest").run_file() end, desc = "Run test file (tmux)" },
  ["<leader>ta"] = { function() require("config.pytest").run_all() end, desc = "Run system tests (tmux)" },
  ["<leader>tx"] = { function() require("config.pytest").stop() end, desc = "Stop pytest (tmux)" },
  ["<leader>tw"] = { function() require("config.pytest").show() end, desc = "Show pytest window" },
}

local spec = legacy[1]
spec.keys = vim.tbl_filter(function(key) return pytest_keys[key[1]] == nil end, spec.keys)

-- Map at startup so these keys do not load neotest.
spec.init = function()
  for lhs, key in pairs(pytest_keys) do
    if key then vim.keymap.set("n", lhs, key[1], { desc = key.desc }) end
  end
end

return legacy
