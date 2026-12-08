local root = vim.fn.tempname()
vim.fn.mkdir(root .. "/a", "p")
vim.fn.mkdir(root .. "/b", "p")
local function write(path, lines) vim.fn.writefile(lines, path) end
local function build(name)
  local dir = root .. "/" .. name
  write(dir .. "/compile_commands.json", { "[]" })
  write(dir .. "/board.dts", { "/dts-v1/;" })
  write(dir .. "/build_info.yml", {
    "cmake:",
    "  devicetree:",
    "    files: ['" .. dir .. "/board.dts']",
    "    include-dirs: ['" .. dir .. "']",
    "    bindings-dirs: ['" .. dir .. "']",
  })
end
build("a")
vim.fn.mkdir(root .. "/.ncs/hidden", "p")
vim.fn.mkdir(root .. "/.git/hidden", "p")
build(".ncs/hidden")
build(".git/hidden")
local store = require("config.clangd_build")
local saved_active = store.active
local selected
store.active = function() return selected end
local context = require("config.devicetree_context")
local function settings()
  local done, result = false, nil
  context.settings(root, function(value) result = value; done = true end)
  assert(vim.wait(5000, function() return done end), "context lookup timed out")
  return result
end
assert(settings().contexts[1].dtsFile == root .. "/a/board.dts")
build("b")
assert(settings() == nil, "ambiguous builds must not be guessed")
selected = root .. "/b"
local result = settings()
assert(result.contexts[1].bindingType == "Zephyr")
assert(#result.contexts[1].overlays == 0)
assert(result.contexts[1].includePaths[1] == selected)
write(selected .. "/app.overlay", { "/ {};" })
write(selected .. "/build_info.yml", {
  "cmake:",
  "  devicetree:",
  "    files: ['" .. selected .. "/board.dts', '" .. selected .. "/app.overlay']",
  "    include-dirs: []",
  "    bindings-dirs: []",
})
assert(settings().contexts[1].overlays[1] == selected .. "/app.overlay")
selected = root .. "/missing"
assert(settings() == nil, "missing selected metadata must not fall back")
store.active = saved_active
local old_env = vim.env.NVIM_CLANGD_COMPILE_COMMANDS_DIR
vim.env.NVIM_CLANGD_COMPILE_COMMANDS_DIR = root .. "/b"
assert(store.active(root) == root .. "/b", "environment must take precedence")
local old_set = store.set
store.set = function() end
store.select(root, root .. "/a")
assert(store.active(root) == root .. "/a", "picker must override the previous environment selection")
assert(settings().contexts[1].dtsFile == root .. "/a/board.dts")
store.set = old_set
vim.env.NVIM_CLANGD_COMPILE_COMMANDS_DIR = old_env
local old_system = vim.system
vim.system = function() error("executable missing") end
assert(settings() == nil, "missing find must not crash")
vim.env.NVIM_CLANGD_COMPILE_COMMANDS_DIR = root .. "/a"
assert(settings() == nil, "missing python must not crash")
vim.env.NVIM_CLANGD_COMPILE_COMMANDS_DIR = old_env
vim.system = old_system
vim.fn.delete(root, "rf")
print("devicetree context tests passed")
