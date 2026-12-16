require "cairo"
require "cairo_xlib"
require "imlib2"
local config = require 'config'
local draw = require 'pkm/draw'
local menu = require 'pkm/menu'
local toggles = require 'pkm/toggles'
local utils = require 'pkm/utils'
local views = require 'pkm/views'

pkmeter = {}
pkmeter.ROOT = config.root or io.popen('pwd'):read('*l')
pkmeter.TITLE = views.window_title(views.current)
config = utils.merge(config, config['['..utils.parse('nodename')..']'] or {})

-- Draw Rounded
-- Draws the widgets into a group and paints it through a rounded rectangle
-- the height of the widget stack, then outlines it with a 1px border.
-- Images are queued and drawn last so the group does not paint over them
function pkmeter:draw_rounded()
  local radius = config.radius or 0
  draw.queue = {}
  cairo_push_group(cr)
  local height = self:draw_widgets()
  local pattern = cairo_pop_group(cr)
  cairo_set_source(cr, pattern)
  draw.rounded_path(0, 0, conky_window.width, height, radius)
  cairo_fill(cr)
  cairo_pattern_destroy(pattern)
  draw.border(conky_window.width, height)
  cairo_surface_flush(cairo_get_target(cr))
  draw.flush_images()
end

-- Draw Widgets
-- Draws the PKMeter widgets and returns the total height of the shown widgets
function pkmeter:draw_widgets()
  local origin = 0
  for _, name in ipairs(self:widget_names()) do
    local widget = require('pkm/widgets/'..name)
    for k,v in pairs(config[name] or {}) do
      widget[k] = widget[k] or v
    end
    widget.origin = origin
    if not self:is_hidden(name) then
      local ok, err = pcall(function()
        if widget.update then widget:update() end
        widget:draw()
      end)
      if not ok then
        io.stderr:write('Widget '..name..' failed: '..tostring(err)..'\n')
      end
      origin = origin + (widget.height or 0)
    elseif widget.stop then
      -- Hidden widgets may release connections or other resources they hold
      local ok, err = pcall(widget.stop, widget)
      if not ok then io.stderr:write('Widget '..name..' stop failed: '..tostring(err)..'\n') end
    end
  end
  return origin
end

-- Widget Names
-- Returns widget names in the saved order, or the config order before any change
function pkmeter:widget_names()
  local names, seen = {}, {}
  for _, name in ipairs(toggles.get('pkmeter', 'order', {})) do
    if utils.contains(config.widgets, name) and not seen[name] then
      table.insert(names, name)
      seen[name] = true
    end
  end
  for _, name in ipairs(config.widgets) do
    if not seen[name] then table.insert(names, name) end
  end
  return names
end

-- Is Hidden
-- Returns true when the widget was turned off from the menu
function pkmeter:is_hidden(name)
  return utils.contains(toggles.get('pkmeter', 'hidden', {}), name)
end

-- Save Layout
-- Saves the widget order and hidden widgets so they replace the config order
function pkmeter:save_layout(names, hidden)
  toggles.set('pkmeter', 'order', names)
  toggles.set('pkmeter', 'hidden', hidden)
end

-- Set Hidden
-- Turns a widget on or off and saves the layout
function pkmeter:set_hidden(name, hidden)
  local list = {}
  for _, other in ipairs(toggles.get('pkmeter', 'hidden', {})) do
    if other ~= name then table.insert(list, other) end
  end
  if hidden then table.insert(list, name) end
  self:save_layout(self:widget_names(), list)
end

-- Move Target
-- Returns the position of the nearest shown widget in the step direction
function pkmeter:move_target(names, name, step)
  local index
  for i, other in ipairs(names) do
    if other == name then index = i end
  end
  local target = index + step
  while names[target] and self:is_hidden(names[target]) do target = target + step end
  return index, names[target] and target
end

-- Move Widget
-- Moves a widget past its nearest shown neighbor and saves the layout
function pkmeter:move_widget(name, step)
  local names = self:widget_names()
  local index, target = self:move_target(names, name, step)
  if not target then return end
  table.remove(names, index)
  table.insert(names, target, name)
  self:save_layout(names, toggles.get('pkmeter', 'hidden', {}))
end

-- Widget At
-- Returns the name, widget, and widget relative y under a window y position
function pkmeter:widget_at(y)
  for _, name in ipairs(self:widget_names()) do
    local widget = require('pkm/widgets/'..name)
    if (not self:is_hidden(name) and widget.origin <= y
        and y < (widget.origin + (widget.height or 0))) then
      return name, widget, y - widget.origin
    end
  end
end

-- Widget Title
-- Returns the display name of a widget
function pkmeter:widget_title(name)
  return require('pkm/widgets/'..name).title or utils.titleize(name)
end

-- Widgets Menu
-- Returns items to turn each widget on or off and to reset the layout
function pkmeter:widgets_menu()
  local items = {}
  for _, name in ipairs(self:widget_names()) do
    local hidden = self:is_hidden(name)
    table.insert(items, {label=self:widget_title(name), checked=not hidden, keep_open=true,
      action=function() self:set_hidden(name, not hidden) end})
  end
  if toggles.get('pkmeter', 'order') then
    table.insert(items, {separator=true})
    table.insert(items, {label='Reset layout', keep_open=true, action=function()
      self:save_layout(nil, nil) end})
  end
  return items
end

-- Menu Items
-- Returns the clicked widget's items followed by global items
function pkmeter:menu_items(name, widget)
  local items = {}
  if widget then
    table.insert(items, {title=self:widget_title(name)})
    if widget.menu then
      for _, item in ipairs(widget:menu()) do table.insert(items, item) end
    elseif widget.onclick then
      table.insert(items, menu.app(widget.onclick))
    end
    local names = self:widget_names()
    if select(2, self:move_target(names, name, -1)) then
      table.insert(items, {label='Move up', action=function() self:move_widget(name, -1) end})
    end
    if select(2, self:move_target(names, name, 1)) then
      table.insert(items, {label='Move down', action=function() self:move_widget(name, 1) end})
    end
    table.insert(items, {label='Hide widget', action=function() self:set_hidden(name, true) end})
    table.insert(items, {separator=true})
  end
  table.insert(items, {title='PKMeter'})
  table.insert(items, {label='Widgets', items=function() return self:widgets_menu() end})
  table.insert(items, {label='Panels', items=views.menu_items})
  table.insert(items, menu.command('Edit config', 'xdg-open '..utils.shell_quote(self.ROOT..'/config.lua')))
  table.insert(items, {label='Reload', action=function() self:signal('USR1') end})
  table.insert(items, {label='Quit', action=function()
    views.close_all()
    self:signal('TERM')
  end})
  return items
end

-- View Menu Items
-- Returns the right click menu items of a view window
function pkmeter:view_menu_items()
  local view = views.module(views.current)
  local items = {}
  if not view.compact_menu then table.insert(items, {title=view.title}) end
  for _, item in ipairs(view.menu and view:menu() or {}) do table.insert(items, item) end
  if not view.compact_menu then table.insert(items, {separator=true}) end
  table.insert(items, {label='Close', action=function()
    toggles.set('views', views.current, nil)
    os.remove(views.pidfile(views.current))
    self:signal('TERM')
  end})
  return items
end

-- View Mouse Event
-- Handles mouse events in a view window: right click opens its menu
function pkmeter:view_mouse_event(event)
  local view = views.module(views.current)
  if menu.mouse(event) then return true end
  if event.type ~= 'button_down' then return end
  if event.button == 'right' then
    menu.open(event.x, event.y, function() return self:view_menu_items() end)
    return true
  end
  if view.click then return view:click(event, event.x, event.y) end
end

-- Draw View
-- Draws a view window and its menu
function pkmeter:draw_view()
  local pointer = not menu.source and self.pointer
  local ok, err = pcall(function()
    views.module(views.current):draw(pointer and pointer.x, pointer and pointer.y)
  end)
  if not ok then io.stderr:write('View '..views.current..' failed: '..tostring(err)..'\n') end
  ok, err = pcall(menu.draw)
  if not ok then io.stderr:write('Menu failed: '..tostring(err)..'\n') end
end

-- Open Menu
-- Opens the right click menu for the widget under x,y and returns true. Empty
-- space only opens it when no widget is shown, so hidden widgets can return.
function pkmeter:open_menu(x, y)
  local name, widget = self:widget_at(y)
  if not widget and self:widget_at(0) then return false end
  menu.open(x, y, function() return self:menu_items(name, widget) end)
  return true
end

-- Signal
-- Sends a signal to this conky process; USR1 reloads and TERM quits
function pkmeter:signal(signal)
  local handle = io.open('/proc/self/stat', 'r')
  local pid = handle and handle:read('n')
  if handle then handle:close() end
  if pid then os.execute('kill -'..signal..' '..math.floor(pid)) end
end

-- Draw Tooltip
-- Draws a tooltip pinned by a click, or the one under the pointer, while no menu is open
function pkmeter:draw_tooltip()
  if menu.source then return end
  local pinned = self.pinned
  if pinned and os.time() < pinned.expires then
    draw.tooltip(pinned.x, pinned.y, pinned.lines)
    return
  end
  self.pinned = nil
  local pointer = self.pointer
  if not pointer then return end
  local _, widget, y = self:widget_at(pointer.y)
  local lines = widget and widget.tooltip and widget:tooltip(pointer.x, y)
  if lines and #lines > 0 then draw.tooltip(pointer.x, pointer.y, lines) end
end

-- Check Position
-- Snap only moved windows when GNOME returns the pointer after a Super-drag
function pkmeter:check_position()
  local grid = math.tointeger(config.snap_grid) or 0
  local view = views.current and views.module(views.current)
  if not self.window_id or (grid <= 0 and not (view and view.moved)) then return end
  local geometry = utils.run_command('xdotool getwindowgeometry --shell '..self.window_id)
  local x, y = geometry:match('X=(%-?%d+)%s+Y=(%-?%d+)')
  if not x then return end
  x, y = tonumber(x), tonumber(y)
  local previous = self.position
  if previous and previous.x == x and previous.y == y then return end

  -- The first entry records the configured position without snapping it.
  local target = {x=x, y=y}
  self.position = target
  if not previous then return end
  if grid > 0 then
    target.x = utils.round(x / grid) * grid
    target.y = utils.round(y / grid) * grid
  end
  if view and view.moved then
    view:moved(target.x - previous.x, target.y - previous.y)
  elseif target.x ~= x or target.y ~= y then
    os.execute(string.format('xdotool windowmove -- %s %d %d 2>/dev/null',
      self.window_id, target.x, target.y))
  end
end

-- Conky Mouse Event
-- Called on conky mouse events
function conky_mouse_event(event)
  if event.type == 'mouse_enter' then pkmeter:check_position() end
  if event.type == 'mouse_move' or (views.current and event.type == 'mouse_enter') then
    pkmeter.pointer = {x=event.x, y=event.y}
  elseif event.type == 'mouse_leave' then
    pkmeter.pointer = nil
  end
  if views.current then return pkmeter:view_mouse_event(event) end
  if menu.mouse(event) then return true end
  if event.type == 'button_down' then
    -- A left click while a tooltip is pinned only closes the tooltip
    local pinned = pkmeter.pinned and os.time() < pkmeter.pinned.expires
    pkmeter.pinned = nil
    if pinned and event.button ~= 'right' then return true end
    -- Ignore events too close to the window edge
    local margin = 2
    if event.x < margin or event.x > (conky_window.width - margin) then return end
    if event.y < margin or event.y > (conky_window.height - margin) then return end
    -- Open the menu on right click
    if event.button == 'right' then
      return pkmeter:open_menu(event.x, event.y)
    end
    -- Process the event; a widget may return tooltip lines to pin at the click
    local _, widget, y = pkmeter:widget_at(event.y)
    local pin = widget and widget.click and widget:click(event, event.x, y)
    if type(pin) == 'table' and pin.lines then
      pkmeter.pinned = {x=event.x, y=event.y, lines=pin.lines, expires=os.time() + (pin.seconds or 5)}
    end
  end
end

-- Undecorate
-- Hides the title bar once with the Motif hint, since conky's undecorated hint
-- also makes the window click-through. Finds the Conky class window by its
-- conkyrc title, since the window manager's frame shares the title.
function pkmeter:undecorate()
  if self.undecorated then return end
  self.undecorated = true
  self.window_id = utils.run_command("for w in $(xdotool search --class Conky); do "..
    "[ \"$(xdotool getwindowname $w)\" = "..utils.shell_quote(self.TITLE).." ] && echo $w; "..
    "done"):match('(%d+)%s*$')
  if self.window_id then
    os.execute("xprop -id "..self.window_id.." -f _MOTIF_WM_HINTS 32c "..
      "-set _MOTIF_WM_HINTS '2, 0, 0, 0, 0' >/dev/null 2>&1 &")
  end
end

-- Conky Main
-- Called by Conky to render the widgets
function conky_main()
  if conky_window == nil then return end
  pkmeter:undecorate()
  views.start()
  local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable,
      conky_window.visual, conky_window.width, conky_window.height)
  cr = cairo_create(cs)
  if views.current then
    pkmeter:draw_view()
  else
    -- Draw the widgets and menu
    pkmeter:draw_rounded()
    local ok, err = pcall(pkmeter.draw_tooltip, pkmeter)
    if not ok then io.stderr:write('Tooltip failed: '..tostring(err)..'\n') end
    ok, err = pcall(menu.draw)
    if not ok then io.stderr:write('Menu failed: '..tostring(err)..'\n') end
  end
  -- Clean up
  cairo_destroy(cr)
  cairo_surface_destroy(cs)
  cr = nil
end
