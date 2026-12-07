-- Run firmware system tests (tests/system) in the dedicated tmux window 5.
local M = {}

local PYTEST_WINDOW = 5

-- Shown in the statusline (plugins/statusline.lua).
local state = { running = false, status = nil, label = nil }

local function redraw_spinner()
  if not state.running then return end
  vim.cmd.redrawstatus()
  vim.defer_fn(redraw_spinner, 120)
end

local function finish(status)
  state.running = false
  state.status = status
  vim.cmd.redrawstatus()
end

function M.is_running()
  return state.running
end

function M.status()
  return state.status
end

function M.label()
  return state.label
end

local function root()
  return vim.fs.root(0, { ".git" }) or vim.fn.getcwd()
end

-- Mirror tests/system/run_simulator.sh so pytest gets the mandatory paths.
local function base_command(repo)
  local python = require("config.python_env").python(repo)
  return {
    python, "-m", "pytest", "-m", "simulator_test", "-rA",
    "--rootdir=" .. vim.fs.joinpath(repo, "tests", "system"),
    "--native-sim-path=" .. vim.fs.joinpath(repo, "main_app", "build_native_clang", "zephyr", "zephyr.exe"),
    "--gsdml-path=" .. vim.fs.joinpath(repo, "descriptions", "GSDML-V2.45-EH-Liquiphant-Multiparameter-XXXXXXXX.xml"),
    "--web2cdi-path=" .. vim.fs.normalize(vim.fs.joinpath(repo, "..", "tools", "web2cdi", "publish", "linux-x64-native", "Web2Cdi")),
  }
end

-- Node id of the test function (and enclosing class) at or above the cursor.
local function nearest_node_id()
  local lines = vim.api.nvim_buf_get_lines(0, 0, vim.api.nvim_win_get_cursor(0)[1], false)
  for i = #lines, 1, -1 do
    local indent, name = lines[i]:match("^(%s*)async%s+def%s+(test[%w_]*)")
    if not name then indent, name = lines[i]:match("^(%s*)def%s+(test[%w_]*)") end
    if name then
      if #indent > 0 then
        for j = i - 1, 1, -1 do
          local class_indent, class = lines[j]:match("^(%s*)class%s+([%w_]+)")
          if class and #class_indent < #indent then return class .. "::" .. name end
        end
      end
      return name
    end
  end
  return nil
end

local function run(target, label)
  local tmux = require("config.tmux")
  if not tmux.available() then
    vim.notify("tmux bridge is not available", vim.log.levels.ERROR, { title = "pytest" })
    return
  end
  local repo = root()
  local cmd = base_command(repo)
  table.insert(cmd, target)
  local command = table.concat(vim.tbl_map(vim.fn.shellescape, cmd), " ")
  if state.running then
    vim.notify("pytest is already running in tmux window 5", vim.log.levels.WARN, { title = "pytest" })
    return
  end
  state.running, state.status, state.label = true, nil, label
  redraw_spinner()
  local submitted = tmux.request({ action = "pytest", command = command, cwd = repo }, function(ok, stem)
    if not ok then
      finish("failed")
      return
    end
    local function poll()
      if vim.fn.filereadable(stem .. ".result") == 1 then
        local code = tonumber(vim.fn.readfile(stem .. ".result")[1])
        vim.fn.delete(stem .. ".sh")
        finish(code == 0 and "success" or "failed")
        vim.notify("pytest finished (exit " .. tostring(code) .. ")",
          code == 0 and vim.log.levels.INFO or vim.log.levels.ERROR, { title = "pytest" })
      else
        vim.defer_fn(poll, 500)
      end
    end
    poll()
  end)
  if not submitted then finish("failed") end
end

function M.run_nearest()
  local name = nearest_node_id()
  if not name then
    vim.notify("No test function above the cursor", vim.log.levels.WARN, { title = "pytest" })
    return
  end
  run(vim.fn.expand("%:p") .. "::" .. name, name)
end

function M.run_file()
  run(vim.fn.expand("%:p"), vim.fn.expand("%:t"))
end

function M.run_all()
  run(vim.fs.joinpath(root(), "tests", "system"), "tests/system")
end

function M.stop()
  require("config.tmux").request({ action = "stop", window = PYTEST_WINDOW })
end

function M.show()
  require("config.tmux").select(PYTEST_WINDOW)
end

return M
