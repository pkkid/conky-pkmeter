----------------------------------
-- Local T3 Code projects shared by the window layout and T3 Projects panel.
----------------------------------
local json = require 'pkm/json'
local socket = require 'socket'
local toggles = require 'pkm/toggles'
local url = require 'socket.url'
local utils = require 'pkm/utils'

local projects = {title='T3 Projects'}
local home = os.getenv('T3CODE_HOME') or os.getenv('HOME')..'/.t3'

-- Position
-- Returns the offset from the top center of the monitor, including any drag
function projects.position()
  return toggles.get('projects', 'position', {x=0, y=42})
end

-- Pins
-- Returns active T3 pins and their raw snapshot, or nil on a failed read
function projects.pins()
  local query = [[WITH pins AS (
    SELECT project_id, title, workspace_root, favicon_path, pinned_at,
      CASE WHEN json_valid(project_icon_json) THEN project_icon_json END AS icon
    FROM projection_projects WHERE deleted_at IS NULL AND archived_at IS NULL AND pinned_at IS NOT NULL
  ) SELECT project_id, title, workspace_root, favicon_path,
    json_extract(icon, '$.kind') AS kind, json_extract(icon, '$.name') AS name,
    json_extract(icon, '$.text') AS text, json_extract(icon, '$.emoji') AS emoji
    FROM pins ORDER BY pinned_at, title]]
  local handle = io.popen('sqlite3 -readonly -json '..utils.shell_quote(home..'/userdata/statev2.sqlite')
    ..' '..utils.shell_quote(query)..' 2>/dev/null')
  if not handle then return end
  local data = handle:read('a')
  if not handle:close() then return end
  if data == '' then return {}, data end
  local ok, rows = pcall(json.decode, data)
  if ok and type(rows) == 'table' then return rows, data end
end

-- Layout
-- Sizes the icon strip and reserves transparent space for the label and menu
function projects.layout(settings, pins)
  local count = pins and #pins or 0
  local vertical = count > 0 and toggles.get('projects', 'vertical', false)
  local length = math.max(vertical and 52 or 116, count * settings.spacing + 12)
  if count == 0 then length = 156 end
  local thickness = settings.height - 20
  local width = vertical and 156 or length
  local left = vertical and toggles.get('projects', 'label_left', false)
  local above = not vertical and count > 0 and toggles.get('projects', 'label_above', false)
  return {
    vertical=vertical, offset=(length - count * settings.spacing) / 2,
    width=width, height=math.max(66, vertical and length or settings.height), -- Four menu rows
    bar_x=left and width-thickness or 0, bar_y=above and 20 or 0,
    bar_width=vertical and thickness or length, bar_height=vertical and length or thickness,
  }
end

-- Server Origin
-- Only use the loopback address of a running local T3 server
local function server_origin()
  local file = io.open(home..'/userdata/server-runtime.json', 'r')
  if not file then return end
  local ok, state = pcall(json.decode, file:read('a'))
  file:close()
  if not ok or type(state) ~= 'table' or not math.tointeger(state.pid) then return end
  local proc = io.open('/proc/'..math.tointeger(state.pid)..'/stat', 'r')
  if not proc then return end
  proc:close()
  if type(state.origin) == 'string' then return state.origin:match('^http://127%.0%.0%.1:%d+$') end
end

-- Blank Thread
-- T3's new-draft link requires text. Launch an idle thread with no message instead.
local function blank_thread(id)
  if not id or id == '' then return nil, 'Missing T3 Code project ID' end
  local origin = server_origin()
  if not origin then
    os.execute("xdg-open 't3code://' &")
    for _ = 1, 50 do
      socket.sleep(0.2)
      origin = server_origin()
      if origin then break end
    end
  end
  if not origin then return nil, 'Start T3 Code and try again' end
  local file = io.open(home..'/userdata/environment-id', 'r')
  local environment = file and file:read('l')
  if file then file:close() end
  if not environment or environment == '' then return nil, 'Could not find the local T3 Code environment' end

  -- Keep the short-lived session in the child process, out of command arguments and files.
  local args = json.encode({projectId=id, title='New thread'})
  local command = 'export PATH="$PATH":'..utils.shell_quote(home..'/bin')
    ..' && token=$(t3 auth session issue --subject mcp-client --label PKMeter'
    ..' --scope orchestration:read --scope orchestration:operate --ttl 20s --token-only)'
    ..' && T3_ACP_MCP_ENDPOINT='..origin..'/mcp T3_ACP_MCP_AUTHORIZATION="Bearer $token"'
    ..' t3 acp-mcp-call t3_thread_launch '..utils.shell_quote(args)
  local ok, response = pcall(json.decode, utils.run_command(command))
  local result = ok and type(response) == 'table' and response.structuredContent
  if type(result) ~= 'table' or type(result.threadId) ~= 'string' or result.projectId ~= id then
    return nil, 'Could not create a blank thread. Check the t3 CLI and project model.'
  end
  return 't3code://threads/'..url.escape(environment)..'/'..url.escape(result.threadId)
end

-- Linked Icon
-- Finds a local favicon declared in a site's HTML, including files served from public/
local function linked_icon(root)
  for _, index in ipairs({'index.html', 'public/index.html', 'src/index.html', 'web/index.html'}) do
    local file = io.open(root..'/'..index, 'r')
    if file then
      local html = file:read(131072) or ''
      file:close()
      for tag in html:gmatch('<link%s[^>]*>') do
        local href = tag:match([[href%s*=%s*['"]([^'"?#]+)]])
        if tag:match([=[rel%s*=%s*['"][^'"]*icon['"]]=]) and href
          and not href:find('%.%.') and not href:find(':') then
          for _, dir in ipairs({'public/', ''}) do
            local path = root..'/'..dir..href:gsub('^/', '')
            local icon = io.open(path, 'rb')
            if icon then icon:close() return path end
          end
        end
      end
    end
  end
end

-- Favicon
-- Checks T3's chosen file, project settings and common repository icon locations
local function favicon(root, selected)
  local paths = {
    'favicon.svg', 'favicon.ico', 'favicon.png', 'public/favicon.svg', 'public/favicon.ico',
    'public/favicon.png', 'web/public/favicon.svg', 'web/public/favicon.ico', 'web/public/favicon.png',
    'app/favicon.ico', 'app/favicon.png', 'app/icon.svg', 'app/icon.png', 'app/icon.ico',
    'src/favicon.ico', 'src/favicon.svg', 'src/app/favicon.ico', 'src/app/icon.svg', 'src/app/icon.png',
    'assets/icon.svg', 'assets/icon.png', 'assets/logo.svg', 'assets/logo.png', '.idea/icon.svg',
    'web/favicon.png',
  }
  local file = io.open(root..'/t3.json', 'r')
  if file then
    local ok, data = pcall(json.decode, file:read('a'))
    file:close()
    local path = ok and type(data) == 'table' and data.iconPath
    if type(path) == 'string' and not path:find('%.%.') and path:sub(1,1) ~= '/' then
      table.insert(paths, 1, path)
    end
  end
  if selected then table.insert(paths, 1, selected) end
  for _, path in ipairs(paths) do
    if path:sub(1,1) ~= '/' then path = root..'/'..path end
    local icon = io.open(path, 'rb')
    if icon then icon:close() return path end
  end
  return linked_icon(root)
end

-- Monogram
-- Matches T3's initials for ordinary project names
local function monogram(name)
  local first, last = name:match('[%w]+'), name:match('([%w]+)%W*$')
  local text = name:match(utf8.charpattern) or '?'
  if first then
    local second = first:match('^.%D*(%d)') or (first ~= last and last:sub(1,1)) or first:sub(-1)
    text = (first:sub(1,1)..second):upper()
  end
  return text
end

-- Items
-- Resolves icons and applies the panel's optional ordering to T3 pins
function projects.items(settings, pins)
  local items, order = {}, {}
  for i, name in ipairs(settings.pin_order) do order[name] = i end
  for i, pin in ipairs(pins or {}) do
    local item = {name=pin.title, project_id=pin.project_id,
      order=order[pin.title] or #settings.pin_order+i}
    if pin.kind == 'lucide' and pin.name then
      item.icon = pin.name
    elseif pin.kind == 'monogram' or pin.kind == 'emoji' then
      item.text = pin.text or pin.emoji
    else
      item.path = favicon(pin.workspace_root, pin.favicon_path)
      if not item.path then item.text = monogram(item.name) end
    end
    table.insert(items, item)
  end
  -- Pin Order
  -- Put explicitly ordered titles first and leave the rest in pin order
  table.sort(items, function(a, b) return a.order < b.order end)
  return items
end

-- Run the CLI away from the draw loop so the panel stays responsive during startup.
if ... == '--open' then
  local link, err = blank_thread(arg[2])
  if link then
    os.execute('xdg-open '..utils.shell_quote(link))
  else
    os.execute('notify-send PKMeter '..utils.shell_quote(err))
  end
end

return projects
