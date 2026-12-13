----------------------------------
-- Project shortcuts for new T3 Code chats.
----------------------------------
local config = require 'config'
local draw = require 'pkm/draw'
local list = require 'pkm/projects'
local menu = require 'pkm/menu'
local toggles = require 'pkm/toggles'
local utils = require 'pkm/utils'
local views = require 'pkm/views'

local projects = {title=list.title, compact_menu=true}
local settings = config.views.projects
local spacing, size = settings.spacing, settings.icon_size
local items, layout, next_check, snapshot
local cache = (os.getenv('XDG_CACHE_HOME') or os.getenv('HOME')..'/.cache')..'/pkmeter/projects'
local retries, fades = {}, {}

-- Refresh
-- Keeps the last list on read errors and reloads Conky when the panel changes size
local function refresh()
  if next_check and os.time() < next_check then return end
  next_check = os.time() + settings.pin_interval
  local pins, data = list.pins()
  if items and (not pins or data == snapshot) then return end
  local updated = list.layout(settings, pins)
  if layout and (layout.width ~= updated.width or layout.height ~= updated.height) then
    return views.restart()
  end
  layout = updated
  snapshot = data
  for _, item in ipairs(items or {}) do
    if item.mask then cairo_surface_destroy(item.mask) end
  end
  items = list.items(settings, pins)
end

-- Icon Mask
-- Keeps the silhouette of Lucide icons and shading of multicolor favicons
local function icon_mask(path, favicon)
  local image = imlib_load_image(path)
  if not image then return end
  imlib_context_set_image(image)
  local w, h = imlib_image_get_width(), imlib_image_get_height()
  if w ~= size or h ~= size then
    local scaled = imlib_create_cropped_scaled_image(0, 0, w, h, size, size)
    imlib_free_image()
    if not scaled then return end
    imlib_context_set_image(scaled)
  end
  local mask = cairo_image_surface_create(CAIRO_FORMAT_A8, size, size)
  local ctx = cairo_create(mask)
  local pixel = imlib_context_get_imlib_color()
  for y = 0, size-1 do
    for x = 0, size-1 do
      imlib_image_query_pixel(x, y, pixel)
      local alpha = pixel.alpha / 255
      if favicon then
        local light = (0.299 * pixel.red + 0.587 * pixel.green + 0.114 * pixel.blue) / 255
        alpha = alpha * (0.35 + 0.65 * light)
      end
      cairo_set_source_rgba(ctx, 1, 1, 1, alpha)
      cairo_rectangle(ctx, x, y, 1, 1)
      cairo_fill(ctx)
    end
  end
  cairo_destroy(ctx)
  imlib_free_image()
  return mask
end

-- Load Icon
-- Loads the local favicon or caches a Lucide SVG independently of the theme
local function load_icon(item)
  if item.path then return icon_mask(item.path, true) end
  local name = item.icon
  if not name or not name:match('^[a-z0-9%-]+$') then return end
  local path = cache..'/lucide-'..name..'-'..size..'.svg'
  local mask = icon_mask(path)
  if mask then return mask end
  if retries[path] and os.time() < retries[path] then return end
  retries[path] = os.time() + 300
  local file = io.open(path, 'r')
  if file then file:close() return end
  local source = 'https://api.iconify.design/lucide/'..name..'.svg?width='..size..'&height='..size
  local quote = utils.shell_quote
  os.execute(string.format('mkdir -p %s && curl -fsS --max-time 10 -o %s %s && mv %s %s &',
    quote(cache), quote(path..'.part'), quote(source), quote(path..'.part'), quote(path)))
end

-- Project At
-- Finds the icon slot under the pointer, excluding the outer padding
local function project_at(x, y)
  if not x or not y then return end
  x, y = x - layout.bar_x, y - layout.bar_y
  local thickness = layout.bar_height
  if layout.vertical then x, y, thickness = y, x, layout.bar_width end
  if y < 4 or y >= thickness - 4 then return end
  local index = math.floor((x - layout.offset) / spacing) + 1
  if items[index] then return index end
end

-- Icon Center
-- Maps a project index to the center of its slot in either orientation
local function icon_center(index)
  local center = layout.offset + (index - 0.5) * spacing
  if layout.vertical then return layout.bar_width/2, center end
  return center, layout.bar_height/2
end

-- Draw Strip
-- Draws the outlined icons and hover highlight relative to the strip
local function draw_strip(hover)
  local width, height = layout.bar_width, layout.bar_height
  cairo_set_source_rgba(cr, utils.hex_to_rgba(config.background))
  draw.rounded_path(0, 0, width, height, config.radius)
  cairo_fill(cr)
  draw.border(width, height)
  if #items == 0 then
    local message = snapshot and 'Pin projects in T3 Code' or 'T3 pins unavailable'
    draw.text{x=width/2, y=height/2+4, text=message, align='center'}
    return
  end

  local highlight_width = layout.vertical and width-8 or spacing-4
  local highlight_height = layout.vertical and spacing-4 or height-8
  for i, item in ipairs(items) do
    local center, middle = icon_center(i)
    local top = math.floor(middle-size/2)
    local fade = math.max(0, math.min(1, (fades[i] or 0) + (i == hover and 0.25 or -0.25)))
    fades[i] = fade
    if fade > 0 then
      cairo_set_source_rgba(cr, 1, 1, 1, fade * 0.12)
      draw.rounded_path(center-highlight_width/2, middle-highlight_height/2,
        highlight_width, highlight_height, 3)
      cairo_fill(cr)
    end
    if not item.text and not item.mask then item.mask = load_icon(item) end
    local opacity = 0.75 + 0.25 * fade
    local color = config.default_font_color..string.format('%02x', utils.round(255 * opacity))
    if item.mask then
      cairo_set_source_rgba(cr, utils.hex_to_rgba(color))
      cairo_mask_surface(cr, item.mask, math.floor(center-size/2), top)
    elseif item.text then
      local background = config.default_font_color..string.format('%02x', utils.round(0x24 * opacity))
      cairo_set_source_rgba(cr, utils.hex_to_rgba(background))
      draw.rounded_path(center-size/2, top, size, size, size/4)
      cairo_fill(cr)
      draw.text{x=center, y=top+size*0.68, text=item.text, font='monospace',
        size=size*0.52, color=color, align='center', maxwidth=size}
    else
      draw.text{x=center, y=top+size*0.75, text=(item.name:match(utf8.charpattern) or '?'):upper(),
        size=size*0.7, color=color, align='center', maxwidth=spacing-6}
    end
  end
end

-- Draw
-- Places the project name on the chosen side of the hovered icon
function projects:draw(x, y)
  refresh()
  local hover = project_at(x, y)
  cairo_save(cr)
  cairo_translate(cr, layout.bar_x, layout.bar_y)
  draw_strip(hover)
  cairo_restore(cr)
  if not hover then return end

  local name = items[hover].name
  local center, middle = icon_center(hover)
  local width = layout.bar_width
  if layout.vertical then
    local left = layout.bar_x > 0
    draw.text{x=left and layout.bar_x-8 or width+8, y=middle+4, text=name,
      align=left and 'right' or 'left', color=config.header, maxwidth=layout.width-width-12}
  else
    local margin = math.min(width/2, draw.text_width{text=name}/2 + 6)
    local baseline = layout.bar_y > 0 and layout.bar_y-6 or layout.bar_height+14
    draw.text{x=math.max(margin, math.min(center, width-margin)), y=baseline, text=name,
      color=config.header, align='center', maxwidth=width-12}
  end
end

-- Enter
-- After a drag Conky can keep hit-testing the old position and discard clicks.
-- Compare the reported origin with X11 and reload at the actual position.
function projects:enter(event)
  if not layout or not event.x_abs or not event.y_abs then return end
  local handle = io.popen("xdotool search --name '^"..pkmeter.TITLE.."$' getwindowgeometry --shell 2>/dev/null")
  if not handle then return end
  local geometry = handle:read('a')
  handle:close()
  local x, y = geometry:match('X=(%-?%d+)%s+Y=(%-?%d+)')
  if not x then return end
  local dx, dy = x - (event.x_abs - event.x), y - (event.y_abs - event.y)
  if math.abs(dx) <= 2 and math.abs(dy) <= 2 then return end
  local position = list.position()
  local scale = conky_window.text_width / layout.width
  if scale <= 0 then return end
  toggles.set('projects', 'position', {x=position.x - math.floor(dx/scale + 0.5),
    y=position.y + math.floor(dy/scale + 0.5)})
  views.restart()
end

-- Click
-- Opens a blank chat in the pinned project
function projects:click(event, x, y)
  if event.button ~= 'left' or not items then return end
  local item = items[project_at(x, y)]
  if not item or not item.project_id then return end
  local quote = utils.shell_quote
  os.execute('cd '..quote(pkmeter.ROOT)..' && lua pkm/projects.lua --open '..quote(item.project_id)..' &')
  return true
end

-- Switch Orientation
-- Saves the new direction and reopens the panel at its new dimensions
local function switch_orientation()
  toggles.set('projects', 'vertical', not toggles.get('projects', 'vertical', false))
  views.restart()
end

-- Menu
-- Offers the other orientation and remembers label placement for each direction
function projects:menu()
  menu.ROW_HEIGHT = 14
  local vertical = toggles.get('projects', 'vertical', false)
  local key = vertical and 'label_left' or 'label_above'
  local before = toggles.get('projects', key, false)
  local label = before and 'Text below' or 'Text above'
  if vertical then label = before and 'Text on right' or 'Text on left' end

  -- Switch Label
  -- Reopen with the transparent label space on the opposite side
  local function switch_label()
    toggles.set('projects', key, not before)
    views.restart()
  end

  return {
    {label=vertical and 'Use horizontal' or 'Use vertical', action=switch_orientation},
    {label=label, action=switch_label},
    {label='Reload', action=views.restart},
  }
end

return projects
