local home  = os.getenv("HOME")
local root  = home .. "/Developer/workspaces"
local shell = "com.superlogical.terminal.shell"

-- folders in root with a .git directory, skipping linked worktrees
local function projects()
  local result, err = rex.exec{
    "find", root, "-mindepth", "2", "-maxdepth", "2", "-type", "d", "-name", ".git",
  }
  if result == nil then error(err, 0) end

  local items = {}
  for marker in result.stdout:gmatch("[^\n]+") do
    local dir = marker:sub(1, -6)
    items[#items + 1] = {
      id       = dir,
      title    = dir:match("[^/]+$"),
      subtitle = "~" .. dir:sub(#home + 1),
      icon     = "folder",
    }
  end

  table.sort(items, function(a, b) return a.title < b.title end)
  return items
end

local function session_named(label)
  local result, err = rex.call("session.list")
  if err ~= nil then error(err, 0) end
  for _, session in ipairs(result.sessions) do
    if session.label == label then return session.session_id end
  end
end

rex.action{
  name        = "open_project",
  title       = "Open Project…",
  description = "Switch to a project's session, or create one",
  category    = "Projects",
  run         = function(ctx)
    local dir, why, detail = rex.ui.pick{
      title       = "Open project",
      placeholder = "Filter projects",
      items       = projects(),
    }
    if dir == nil then
      if why == "cancelled" then return end
      rex.log("warn", "open_project: " .. why .. " " .. (detail or ""))
      return
    end

    local label = dir:match("[^/]+$")
    local id = session_named(label)
    if id == nil then
      local result, err = rex.call("session.create", {
        label           = label,
        initial_windows = {
          {
            layout = rex.layout.block{
              flavor  = shell,
              options = { cwd = dir },
            },
          },
        },
      })
      if err ~= nil then error(err, 0) end
      id = result.session_id
    end
    rex.client.queue("session.select", { session_id = id })
  end,
}

rex.bind("alt+cmd+n", "open_project")
