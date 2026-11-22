local terminal = "com.superlogical.terminal"

local function read(path)
  local f = io.open(path, "r")
  if f == nil then return nil end
  local text = f:read("*a")
  f:close()
  return text
end

local function focused_folder()
  local process, err = rex.block.call(terminal, "process", {})
  if err ~= nil then error(err, 0) end
  local cwd = process.foreground and process.foreground.cwd
  if cwd == nil then error("Focus a terminal to run a script.", 0) end
  return cwd
end

rex.action{
  name        = "run_script",
  title       = "Run Script…",
  description = "Run an npm script below the focused pane",
  category    = "Projects",
  run         = function(ctx)
    -- search upwards like npm, so subfolders of a project work
    local start = focused_folder()
    local dir, text = start, nil
    while dir ~= nil and dir ~= "" do
      text = read(dir .. "/package.json")
      if text ~= nil then break end
      dir = dir:match("^(.*)/[^/]+$")
    end
    if text == nil then error("No package.json in " .. start .. " or above.", 0) end

    local package, err = rex.json.decode(text)
    if package == nil then error("Could not read " .. dir .. "/package.json: " .. err, 0) end

    local items = {}
    for name, command in pairs(package.scripts or {}) do
      items[#items + 1] = {
        id     = name,
        title  = name,
        detail = command,
        icon   = "terminal",
      }
    end
    if #items == 0 then error("package.json has no scripts.", 0) end
    table.sort(items, function(a, b) return a.title < b.title end)

    local name, why, detail = rex.ui.pick{
      title       = "Run script",
      placeholder = "Filter npm scripts",
      items       = items,
    }
    if name == nil then
      if why == "cancelled" then return end
      rex.log("warn", "run_script: " .. why .. " " .. (detail or ""))
      return
    end

    local split, err = rex.session.new_split{
      anchor_id = ctx.block_id,
      direction = "vertical",
      side      = "after",
      focus     = true,
      layout    = rex.layout.block{
        flavor  = terminal .. ".shell",
        label   = name,
        -- typed into an interactive shell so nvm puts node on PATH
        options = {
          cwd           = dir,
          initial_input = "npm run " .. name .. "\r",
        },
      },
    }
    if err ~= nil then error(err, 0) end
    return { block_id = split.block_ids[1] }
  end,
}

rex.bind("alt+cmd+r", "run_script")
