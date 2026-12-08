local M = {}
local generations = {}

local function run(cmd, callback)
  local ok = pcall(vim.system, cmd, { text = true }, function(result)
    vim.schedule(function() callback(result) end)
  end)
  if not ok then vim.schedule(function() callback({ code = -1 }) end) end
end

function M.settings(root, callback)
  if not root then callback(nil); return end
  local function parse(metadata)
    if vim.fn.filereadable(metadata) ~= 1 then callback(nil); return end
    local script = vim.fn.stdpath("config") .. "/bin/nvim-devicetree-context"
    run({ "python3", script, metadata }, function(result)
      if result.code ~= 0 then callback(nil); return end
      local ok, context = pcall(vim.json.decode, result.stdout)
      if not ok or type(context) ~= "table" then callback(nil); return end
      callback({ defaultBindingType = "Zephyr", allowAdhocContexts = true, contexts = { context } })
    end)
  end

  local selected = require("config.clangd_build").active(root)
  if selected then
    parse(vim.fs.joinpath(selected, "build_info.yml"))
    return
  end
  run({ "find", root, "(", "-name", ".git", "-o", "-name", ".ncs", ")", "-type", "d", "-prune",
    "-o", "-name", "build_info.yml", "-type", "f", "-print" }, function(result)
    if result.code ~= 0 then callback(nil); return end
    local candidates = {}
    for _, path in ipairs(vim.split(result.stdout or "", "\n", { trimempty = true })) do
      if vim.fn.filereadable(vim.fs.joinpath(vim.fs.dirname(path), "compile_commands.json")) == 1 then
        table.insert(candidates, path)
      end
    end
    if #candidates ~= 1 then callback(nil); return end
    parse(candidates[1])
  end)
end

function M.refresh(root)
  if not root then return end
  generations[root] = (generations[root] or 0) + 1
  local generation = generations[root]
  M.settings(root, function(settings)
    if generations[root] ~= generation then return end
    for _, client in ipairs(vim.lsp.get_clients({ name = "devicetree_ls" })) do
      if client.config.root_dir == root and client.initialized then
        client.config.settings = client.config.settings or {}
        client.config.settings.devicetree = settings
          or { defaultBindingType = "Zephyr", allowAdhocContexts = true, contexts = {} }
        client:notify("workspace/didChangeConfiguration", { settings = client.config.settings })
      end
    end
  end)
end

return M
