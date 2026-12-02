-- The V2 service stores sessions under the host project directory, not the
-- devcontainer mount path. Returns nil outside the devcontainer workspace.
local function session_directory()
  local cwd = vim.fn.getcwd()
  local container_root = vim.env.NVIM_DEV_CONTAINER_WORKSPACE
  local host_root = vim.env.NVIM_DEV_HOST_ROOT
  if not (container_root and host_root) then return cwd end
  container_root = container_root:gsub("/$", "")
  if cwd ~= container_root and cwd:sub(1, #container_root + 1) ~= container_root .. "/" then return nil end
  return host_root:gsub("/$", "") .. cwd:sub(#container_root + 1)
end

-- Like require("opencode").ask(), but sends the prompt to a new session
-- instead of the most recently updated one.
local function ask_in_new_session(default)
  local Promise = require("opencode.promise")
  require("opencode.server.discovery")
    .get()
    :next(function(server)
      local context = require("opencode.context").new(server)
      return require("opencode.ui.ask").ask(default, context):next(function(input)
        local directory = session_directory()
        if not directory then
          context:resume()
          return Promise.reject("OpenCode: directory is outside the devcontainer workspace")
        end
        local text = context:render(input).output:plaintext()
        return server
          :request("/api/session", "POST", { location = { directory = directory } })
          :next(function(response) return server:prompt(response.data.id, text) end)
          :next(function() context:clear() end)
          :catch(function(err)
            context:resume()
            return Promise.reject(err)
          end)
      end)
    end)
    :catch(function(err)
      if err then vim.notify(err, vim.log.levels.ERROR, { title = "opencode" }) end
    end)
end

return {
  {
    "nickjvandyke/opencode.nvim",
    dependencies = { "folke/snacks.nvim" },
    keys = {
      { "<leader>oa", function() ask_in_new_session("@this: ") end, mode = "n", desc = "Ask opencode at cursor (new session)" },
      { "<leader>oa", function() ask_in_new_session("@this: ") end, mode = "x", desc = "Ask opencode about selection (new session)" },
      { "<leader>oo", function() require("opencode").select() end, mode = { "n", "x" }, desc = "Select opencode action" },
      { "go", function() return require("opencode").operator("@this ") end, mode = { "n", "x" }, expr = true, desc = "Add range to opencode" },
      { "goo", function() return require("opencode").operator("@this ") .. "_" end, mode = { "n", "x" }, expr = true, desc = "Add line to opencode" },
    },
    init = function()
      local function mapped_path(buf)
        local path = vim.api.nvim_buf_get_name(buf)
        local container_root = vim.env.NVIM_DEV_CONTAINER_WORKSPACE
        local host_root = vim.env.NVIM_DEV_HOST_ROOT
        if path ~= "" and container_root and host_root then
          local prefix = container_root:gsub("/$", "") .. "/"
          if path:find(prefix, 1, true) == 1 then return host_root .. "/" .. path:sub(#prefix + 1) end
        end
        return path
      end

      local function format_mapped(context, opts)
        local path = mapped_path(opts.buf or context.buf)
        if path == "" then return nil end
        local cwd = vim.fn.getcwd()
        local container_root = vim.env.NVIM_DEV_CONTAINER_WORKSPACE
        local host_root = vim.env.NVIM_DEV_HOST_ROOT
        if container_root and host_root then
          container_root = container_root:gsub("/$", "")
          if cwd == container_root or cwd:sub(1, #container_root + 1) == container_root .. "/" then
            cwd = host_root:gsub("/$", "") .. cwd:sub(#container_root + 1)
          end
        end
        return require("opencode").format({ path = path, from = opts.from, to = opts.to, rel = cwd })
      end

      -- The V2 service stores sessions under the host project directory, not
      -- the devcontainer mount path. Keep session lookup aligned with @buffer.
      if vim.env.NVIM_DEV_CONTAINER_WORKSPACE and vim.env.NVIM_DEV_HOST_ROOT then
        local server = require("opencode.server")
        server.get_sessions = function(self)
          local directory = session_directory()
          if not directory then
            return require("opencode.promise").reject("OpenCode: directory is outside the devcontainer workspace")
          end
          local path = "/api/session?directory=" .. vim.uri_encode(directory) .. "&order=desc&parentID=null"
          return self:request(path, "GET"):next(function(response)
            return require("opencode.promise").resolve(response and response.data or {})
          end)
        end
      end

      vim.g.opencode_opts = {
        server = {
          url = vim.env.OPENCODE_SERVER_URL,
          start = false,
        },
        -- The TUI auto-accepts permission requests (cli.json:
        -- session.permissions = "autoaccept"), so by the time a Neovim prompt
        -- is answered the request is already gone (PermissionNotFoundError).
        events = {
          permissions = { enabled = false },
        },
        contexts = {
          ["@this"] = function(context)
            if context.range then
              local from = { context.range.from[1] }
              local to = { context.range.to[1] }
              if context.range.kind ~= "line" then
                from[2] = context.range.from[2] + 1
                to[2] = context.range.to[2] + 1
              end
              return format_mapped(context, { buf = context.buf, from = from, to = to })
            end
            return format_mapped(context, { buf = context.buf, from = { context.cursor[1], context.cursor[2] + 1 } })
          end,
          ["@buffer"] = function(context) return format_mapped(context, { buf = context.buf }) end,
        },
      }
      vim.o.autoread = true
    end,
  },
}
