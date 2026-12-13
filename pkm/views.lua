----------------------------------
-- Author: Michael Shepanski
-- Views are extra windows from config.views, each drawn by pkm/views/<name>.lua
-- in its own conky process started with PKMETER_VIEW=<name>. Open views are
-- saved to toggles.json and reopened when the main window starts.
----------------------------------
local config = require 'config'
local toggles = require 'pkm/toggles'
local utils = require 'pkm/utils'

local views = {}
views.current = config.views and config.views[os.getenv('PKMETER_VIEW') or ''] and os.getenv('PKMETER_VIEW')
views.started = false   -- Set once the pid file is written or saved views are opened

-- Window Title
-- Keeps Conky and X11 lookups in sync without changing saved panel keys
function views.window_title(name)
  if name == 'projects' then name = require('pkm/projects').title end
  if name == 'reddit' then name = require('pkm/reddit').title end
  return name and 'PKMeter '..name or 'PKMeter'
end

-- Names
-- Returns the configured view names in sorted order
function views.names()
  local names = {}
  for name in pairs(config.views or {}) do table.insert(names, name) end
  table.sort(names)
  return names
end

-- Module
-- Returns the drawing module of a view
function views.module(name)
  return require('pkm/views/'..name)
end

-- Pid File
-- Returns the path of the file holding a view's process id
function views.pidfile(name)
  return '/tmp/pkmeter-view-'..name..'.pid'
end

-- Self Pid
-- Returns the process id of this conky process
function views.self_pid()
  local handle = io.open('/proc/self/stat', 'r')
  local pid = handle and handle:read('n')
  if handle then handle:close() end
  return pid and math.floor(pid)
end

-- Pid
-- Returns the process id of a running view window, or nil
function views.pid(name)
  local handle = io.open(views.pidfile(name), 'r')
  local pid = handle and handle:read('n')
  if handle then handle:close() end
  if not pid then return nil end
  pid = math.floor(pid)
  local comm = io.open('/proc/'..pid..'/comm', 'r')
  local running = comm and comm:read('l') == 'conky'
  if comm then comm:close() end
  return running and pid or nil
end

-- Open
-- Starts a view window unless it is already running
function views.open(name)
  if views.pid(name) then return end
  local conkyrc = conky_config or 'conkyrc'
  if conkyrc:sub(1, 1) ~= '/' then conkyrc = pkmeter.ROOT..'/'..conkyrc end
  local quote = utils.shell_quote
  os.execute(string.format('cd %s && PKMETER_VIEW=%s setsid conky -c %s >/dev/null 2>&1 &',
    quote(utils.config_dir()), quote(name), quote(conkyrc)))
end

-- Restart
-- Use a fresh process so Conky forgets its cached X11 window when the panel moves
function views.restart()
  if views.restarting then return end
  views.restarting = true
  os.remove(views.pidfile(views.current))
  views.open(views.current)
  pkmeter:signal('TERM')
end

-- Close
-- Stops a running view window
function views.close(name)
  local pid = views.pid(name)
  if pid then os.execute('kill '..pid) end
  os.remove(views.pidfile(name))
end

-- Set
-- Opens or closes a view window and saves the choice
function views.set(name, open)
  toggles.set('views', name, open or nil)
  if open then views.open(name) else views.close(name) end
end

-- Close All
-- Stops every running view window without changing the saved choices
function views.close_all()
  for _, name in ipairs(views.names()) do views.close(name) end
end

-- Start
-- Writes this view's pid file, or reopens saved views from the main window
function views.start()
  if views.started then return end
  views.started = true
  if views.current then
    local handle = io.open(views.pidfile(views.current), 'w')
    if handle then
      handle:write(tostring(views.self_pid()))
      handle:close()
    end
    return
  end
  for _, name in ipairs(views.names()) do
    if toggles.get('views', name) then views.open(name) end
  end
end

-- Menu Items
-- Returns a checkbox item for each view to open or close its window
function views.menu_items()
  local items = {}
  for _, name in ipairs(views.names()) do
    local open = views.pid(name) ~= nil
    table.insert(items, {label=views.module(name).title, checked=open,
      action=function() views.set(name, not open) end})
  end
  return items
end

return views
