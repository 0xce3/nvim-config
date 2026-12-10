-- Run with: nvim --headless -u NONE -i NONE -l tests/vscode_task_inputs_test.lua
vim.opt.runtimepath:append(vim.fn.stdpath("data") .. "/lazy/vs-tasks.nvim")
vim.opt.runtimepath:append(vim.fn.stdpath("data") .. "/lazy/telescope.nvim")
vim.opt.runtimepath:append(vim.fn.stdpath("data") .. "/lazy/plenary.nvim")
local root = vim.fn.tempname()
vim.fn.mkdir(root .. "/.vscode", "p")
vim.fn.writefile({ '{"version":"2.0.0","tasks":[{"label":"Build","type":"shell","command":"true"}]}' }, root .. "/.vscode/tasks.json")
vim.cmd.cd(root)

local warnings = {}
vim.notify = function(message) warnings[#warnings + 1] = message end
local spec = dofile(vim.fn.stdpath("config") .. "/lua/plugins/vscode_tasks.lua")
spec.config()
local labels = require("config.vscode_debug").task_labels()
assert(vim.deep_equal(labels, { "Build" }), vim.inspect(labels))
assert(#warnings == 0, vim.inspect(warnings))
vim.fn.writefile({
  '{"tasks":[{"label":"Build","type":"shell","command":"echo ${input:target}"}],"inputs":[{"id":"target","type":"promptString","default":"board"}]}',
}, root .. "/.vscode/tasks.json")
local inputs = require("vstask.Parse").Inputs()
assert(inputs.target and inputs.target.value == "board", vim.inspect(inputs))
assert(#warnings == 0, vim.inspect(warnings))
vim.fn.delete(root, "rf")
