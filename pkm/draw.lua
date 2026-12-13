----------------------------------
-- Author: Michael Shepanski
-- Derivative from Zineddine SAIBI
-- Original License GPL-3.0
-- https://www.github.com/SZinedine/namoudaj-conky
----------------------------------
require "cairo"
require "imlib2"
local config = require 'config'
local utils = require 'pkm/utils'

draw = {}

-- Draw Bar Graph
--  args.value (number): Value of the bar. Default is 0.
--  args.x (number): x-coordinate where the rectangle will be drawn. Default is 0.
--  args.y (number): y-coordinate where the rectangle will be drawn. Default is 0.
--  args.width (number): Width of the rectangle. Default is 10.
--  args.height (number): Height of the rectangle. Default is 10.
--  args.origin (string): Origin of the bar {bottom, top, left, right}. Default is left.
--  args.color (string): Color of the rectangle in hex. Default is #ffffff.
--  args.maxvalue (number): Max value of the chart (defaults to max args.data).
--  args.logscale (boolean): Set true for log scale.
--  args.bgcolor (string): Color of the background rectangle. Default is #00000000.
function draw.bargraph(args)
  local value = args.value or 0
  local x = args.x or 0
  local y = args.y or 0
  local width = args.width or 10
  local height = args.height or 10
  local origin = args.origin or 'left'
  local color = args.color or '#ffffff'
  local maxvalue = args.maxvalue or 100
  local logscale = args.logscale or false
  local bgcolor = args.bgcolor or '#00000000'
  local fullpx = args.fullpx

  if value > maxvalue then value = maxvalue end
  if logscale then
    value = value > 0 and math.log(value) or 0
    maxvalue = maxvalue > 0 and math.log(maxvalue) or 1
  end
  if fullpx == nil then fullpx = config.fullpx end
  draw.rectangle{x=x, y=y, width=width, height=height, color=bgcolor}
  cairo_set_source_rgba(cr, utils.hex_to_rgba(color))
  if origin == 'bottom' then
    local barheight = (height / maxvalue) * value
    if fullpx then barheight = math.ceil(barheight) end
    cairo_rectangle(cr, x, y+height-barheight, width, barheight)
  elseif origin == 'top' then
    local barheight = (height / maxvalue) * value
    if fullpx then barheight = math.ceil(barheight) end
    cairo_rectangle(cr, x, y, width, barheight)
  elseif origin == 'left' then
    local barwidth = (width / maxvalue) * value
    if fullpx then barwidth = math.ceil(barwidth) end
    cairo_rectangle(cr, x, y, barwidth, height)
  elseif origin == 'right' then
    local barwidth = (width / maxvalue) * value
    if fullpx then barwidth = math.ceil(barwidth) end
    cairo_rectangle(cr, x+width-barwidth, y, barheight, height)
  end
  cairo_fill(cr)
end

-- Draw Graph
--  args.data (table): Table of numbers representing data (oldest first).
--  args.x (number): x-coordinate where the rectangle will be drawn. Default is 0.
--  args.y (number): y-coordinate where the rectangle will be drawn. Default is 0.
--  args.width (number): Width of the rectangle. Default is 10.
--  args.height (number): Height of the rectangle. Default is 10.
--  args.origin (string): Origin of the bar {bottomright, topright}. Default is bottomright.
--  args.color (string): Color of the rectangle in hex format. Default is #ffffff.
--  args.linewidth (number): Width of the line. Default is 1.
--  args.maxvalue (number): Max value of the chart (defaults to max args.data).
--  args.minvalue (number): Min value of the chart (static lower bound, default 0).
--  args.minmaxvalue (number): Minimum Max-value of the chart (so small numbers are not blown out).
--  args.logscale (boolean): Set true for log scale.
--  args.bgcolor (string): Color of the background rectangle. Default is #00000000.
function draw.graph(args)
  local data = args.data
  if data == nil then error('data is required') end
  local x = args.x or 0
  local y = args.y or 0
  local width = args.width or 10
  local height = args.height or 10
  local origin = args.origin or 'bottom'
  local color = args.color or '#ffffff'
  local linewidth = args.linewidth or 1
  local maxvalue = args.maxvalue or math.max(table.unpack(data))
  local minvalue = args.minvalue or 0
  local minmaxvalue = args.minmaxvalue or nil
  local logscale = args.logscale or false
  local bgcolor = args.bgcolor or '#00000000'
  local fullpx = args.fullpx

  if minmaxvalue then maxvalue = math.max(maxvalue, minmaxvalue) end
  if fullpx == nil then fullpx = config.fullpx end
  draw.rectangle{x=x, y=y, width=width, height=height, color=bgcolor}
  cairo_set_source_rgba(cr, utils.hex_to_rgba(color))
  cairo_set_line_width(cr, linewidth)
  local range = maxvalue - minvalue
  for i=1, #data do
    local value = math.max(math.min(data[i], maxvalue) - minvalue, 0)
    if logscale then
      value = value > 0 and math.log(value) or 0
      local logrange = range > 0 and math.log(range) or 1
      barheight = (height / logrange) * value
    else
      barheight = range > 0 and (height / range) * value or 0
    end
    if fullpx then
      barheight = math.ceil(barheight)
    end
    if origin == 'bottom' then
      local cx, cy = x+(linewidth/2) + ((i-1)*linewidth), y+height
      cairo_move_to(cr, cx, cy)
      cairo_rel_line_to(cr, 0, barheight*-1)
    elseif origin == 'top' then
      local cx, cy = x+(linewidth/2) + ((i-1)*linewidth), y
      cairo_move_to(cr, cx, cy)
      cairo_rel_line_to(cr, 0, barheight)
    end
    cairo_stroke(cr)
  end
end

-- Draw Image
--  args.x (number): x-coordinate where the image will be rendered.
--  args.y (number): y-coordinate where the image will be rendered.
--  args.path (string): Path to image to be rendered.
--  args.width (number): Width of the image. Default is nil
--  args.height (number): Height of the image. Default is nil
function draw.image(args)
  if draw.queue then table.insert(draw.queue, args) return end
  local x = args.x or 0
  local y = args.y or 0
  local path = args.path or error('path is required')
  local width = args.width
  local height = args.height

  local img = imlib_load_image(path)
  if img == nil then return end
  imlib_context_set_image(img)
  if width or height then
    local origwidth = imlib_image_get_width()
    local origheight = imlib_image_get_height()
    local aspectratio = origwidth / origheight
    if width and not height then
      width, height = width, width / aspectratio
    elseif height and not width then
      width, height = height * aspectratio, height
    else
      width, height = width or origwidth, height or origheight
    end
    img = imlib_create_cropped_scaled_image(0, 0, origwidth, origheight, width, height)
    imlib_context_set_image(img)
  end
  imlib_render_image_on_drawable(x, y)
  imlib_free_image()
  img = nil
end

-- Flush Images
-- Draws the images queued by draw.image while a cairo group was open
function draw.flush_images()
  local queue = draw.queue or {}
  draw.queue = nil
  for _, args in ipairs(queue) do draw.image(args) end
end

-- Draw Rectangle
--  args.x (number): x-coordinate where the rectangle will be drawn. Default is 0.
--  args.y (number): y-coordinate where the rectangle will be drawn. Default is 0.
--  args.width (number): Width of the rectangle. Default is 10.
--  args.height (number): Height of the rectangle. Default is 10.
--  args.color (string): Color of the rectangle in hex. Default is #ffffff.
function draw.rectangle(args)
  local x = args.x or 0
  local y = args.y or 0
  local width = args.width or 10
  local height = args.height or 10
  local color = args.color or '#ffffff'

  cairo_set_source_rgba(cr, utils.hex_to_rgba(color))
  cairo_rectangle(cr, x, y, width, height)
  cairo_fill(cr)
end

-- Rounded Rectangle Path
-- Adds a rectangle path with rounded corners to cr without filling it
function draw.rounded_path(x, y, width, height, radius)
  radius = math.max(0, math.min(radius or 0, width / 2, height / 2))
  cairo_new_sub_path(cr)
  cairo_arc(cr, x+width-radius, y+radius, radius, -math.pi/2, 0)
  cairo_arc(cr, x+width-radius, y+height-radius, radius, 0, math.pi/2)
  cairo_arc(cr, x+radius, y+height-radius, radius, math.pi/2, math.pi)
  cairo_arc(cr, x+radius, y+radius, radius, math.pi, 3*math.pi/2)
  cairo_close_path(cr)
end

-- Panel Border
-- Outlines the rounded panel with the theme's one-pixel border
function draw.border(width, height)
  if not config.border or height <= 0 then return end
  cairo_set_source_rgba(cr, utils.hex_to_rgba(config.border))
  cairo_set_line_width(cr, 1)
  draw.rounded_path(0.5, 0.5, width-1, height-1, (config.radius or 0)-0.5)
  cairo_stroke(cr)
end

-- Draw Ring
--  args.x (number): x-coordinate where the ring will be drawn. Default is 0.
--  args.y (number): y-coordinate where the ring will be drawn. Default is 0.
--  args.radius (number): Radius of the ring. Default is 100.
--  args.width (number): Width of the ring. Default is 10.
--  args.angle_start (number): Starting angle of the ring. Default is 0.
--  args.angle_end (number): Ending angle of the ring. Default is 360.
--  args.color (string): Color of the ring in hex. Default is #ffffff.
function draw.ring(args)
  local x = args.x or 0
  local y = args.y or 0
  local radius = args.radius or 100
  local width = args.width or 10
  local angle_start = args.angle_start or 0
  local angle_end = args.angle_end or 360
  local color = args.color or '#ffffff'

  angle_start = angle_start * (2 * math.pi / 360) - (math.pi / 2)
  angle_end = angle_end * (2 * math.pi / 360) - (math.pi / 2)
  cairo_set_line_width(cr, width)
  cairo_set_source_rgba(cr, utils.hex_to_rgba(color))
  cairo_arc(cr, x, y, radius, angle_start, angle_end)
  cairo_stroke(cr)
end

-- Draw Dot
-- Draws a small filled circle
--  args.x, args.y (number): Center of the dot. Default is 0.
--  args.radius (number): Radius of the dot. Default is 1.
--  args.color (string): Color of the dot in hex. Default is #ffffff.
function draw.dot(args)
  cairo_set_source_rgba(cr, utils.hex_to_rgba(args.color or '#ffffff'))
  cairo_arc(cr, args.x or 0, args.y or 0, args.radius or 1, 0, 2 * math.pi)
  cairo_fill(cr)
end

-- Draw Ring Graph
--  args.value (number): Value of the ring. Default is 0.
--  args.x (number): x-coordinate where the ring will be drawn. Default is 0.
--  args.y (number): y-coordinate where the ring will be drawn. Default is 0.
--  args.radius (number): Radius of the ring. Default is 100.
--  args.width (number): Width of the ring. Default is 10.
--  args.angle_start (number): Starting angle of the ring. Default is 0.
--  args.angle_end (number): Ending angle of the ring. Default is 360.
--  args.color (string): Color of the ring in hex. Default is #ffffff.
--  args.maxvalue (number): Max value of the chart (defaults to max args.data).
--  args.bgcolor (string): Color of the background ring. Default is #00000000.
function draw.ringgraph(args)
  local value = args.value or 0
  local x = args.x or 0
  local y = args.y or 0
  local radius = args.radius or 100
  local width = args.width or 10
  local angle_start = args.angle_start or 0
  local angle_end = args.angle_end or 360
  local color = args.color or '#ffffff'
  local maxvalue = args.maxvalue or 100
  local bgcolor = args.bgcolor or '#00000000'

  if value > maxvalue then value = maxvalue end
  local progress = (value / maxvalue) * (angle_end - angle_start)
  draw.ring{x=x, y=y, radius=radius, width=width, angle_start=angle_start, angle_end=angle_end, color=bgcolor}
  draw.ring{x=x, y=y, radius=radius, width=width, angle_start=angle_start, angle_end=angle_start+progress, color=color}
end


-- Draw Text
-- x (number): x-coordinate where the text will be written. Default is 0
-- y (number): y-coordinate where the text will be written. Default is 0
-- text (string): Text to be written. Default is an empty string
-- font (string): Name of the font to be used. Default is "DejaVu Sans"
-- size (number): Size of the font. Default is 12
-- color (number): Color of the text in hexadecimal format. Default is 0xffffff
-- bold (boolean): Set true for bold
-- italic (boolean): Set true for italic
-- align (string): Alignment of the text {left, center, right}
-- maxwidth (number): Maximum width of the text. Default is nil (no limit)
function draw.text(args)
  local x = args.x or 0
  local y = args.y or 0
  local text = args.text or ""
  local font = args.font or config.default_font
  local size = args.size or config.default_font_size
  local color = args.color or config.default_font_color
  local bold = args.bold == nil and config.default_font_bold or args.bold
  local italic = args.italic == nil and config.default_font_italic or args.italic
  local align = args.align or 'left'
  local maxwidth = args.maxwidth

  local font_face = bold and CAIRO_FONT_WEIGHT_BOLD or CAIRO_FONT_WEIGHT_NORMAL
  local font_slant = italic and CAIRO_FONT_SLANT_ITALIC or CAIRO_FONT_SLANT_NORMAL
  cairo_select_font_face(cr, font, font_slant, font_face)
  cairo_set_font_size(cr, size)
  cairo_set_source_rgba(cr, utils.hex_to_rgba(color))
  local x_align
  local extents = cairo_text_extents_t:create()
  tolua.takeownership(extents)
  cairo_text_extents(cr, text, extents)

  -- Truncate text if it exceeds max_width
  if maxwidth and extents.width > maxwidth then
    local truncated_text = text
    while extents.width > maxwidth and #truncated_text > 0 do
      truncated_text = truncated_text:sub(1, utf8.offset(truncated_text, -1) - 1)
      local newextents = cairo_text_extents_t:create()
      tolua.takeownership(newextents)
      cairo_text_extents(cr, truncated_text..'...', newextents)
      extents = newextents
    end
    text = truncated_text..'...'
  end

  -- Set alignment
  if align == 'left' or align == 'l' then
    x_align = x
  elseif align == 'center' or align == 'c' then
    x_align = x - ((extents.width + extents.x_bearing) / 2)
  elseif align == 'right' or align == 'r' then
    x_align = x - (extents.width + extents.x_bearing)
  else
    x_align = x
  end
  cairo_move_to(cr, x_align, y)
  cairo_show_text(cr, text)
  cairo_stroke(cr)
  return extents.width + extents.x_bearing
end

-- Text Width
-- Returns the drawn width of text using the same font arguments as draw.text
function draw.text_width(args)
  local bold = args.bold == nil and config.default_font_bold or args.bold
  local italic = args.italic == nil and config.default_font_italic or args.italic
  cairo_select_font_face(cr, args.font or config.default_font,
    italic and CAIRO_FONT_SLANT_ITALIC or CAIRO_FONT_SLANT_NORMAL,
    bold and CAIRO_FONT_WEIGHT_BOLD or CAIRO_FONT_WEIGHT_NORMAL)
  cairo_set_font_size(cr, args.size or config.default_font_size)
  local extents = cairo_text_extents_t:create()
  tolua.takeownership(extents)
  cairo_text_extents(cr, args.text or '', extents)
  return extents.width + extents.x_bearing
end

-- Draw Line
--  args.x1, args.y1 (number): Starting point of the line.
--  args.x2, args.y2 (number): Ending point of the line.
--  args.width (number): Width of the line. Default is 1.
--  args.color (string): Color of the line in hex. Default is #ffffff.
function draw.line(args)
  cairo_set_source_rgba(cr, utils.hex_to_rgba(args.color or '#ffffff'))
  cairo_set_line_width(cr, args.width or 1)
  cairo_move_to(cr, args.x1 or 0, args.y1 or 0)
  cairo_line_to(cr, args.x2 or 0, args.y2 or 0)
  cairo_stroke(cr)
end

-- Draw Curve
-- Draws data as a smooth line through evenly spaced points, scaled from zero to the largest value
--  args.data (table): Values to plot, left to right. Required.
--  args.x, args.y (number): Top left corner of the plot area. Default is 0.
--  args.width, args.height (number): Size of the plot area. Default is 10.
--  args.maxvalue (number): Top of the scale, to share one scale across curves. Default is the largest value.
--  args.minmaxvalue (number): Smallest value used as the top of the scale. Default is 1.
--  args.color (string): Line color. Default is #ffffff.
--  args.linewidth (number): Line width. Default is 1.5.
--  args.bgcolor (string): Background color of the plot area. Default is transparent.
function draw.curve(args)
  local data = args.data
  local x, y = args.x or 0, args.y or 0
  local width, height = args.width or 10, args.height or 10
  local linewidth = args.linewidth or 1.5
  local maxvalue = math.max(args.minmaxvalue or 1, args.maxvalue or math.max(table.unpack(data)))
  if args.bgcolor then draw.rectangle{x=x, y=y, width=width, height=height, color=args.bgcolor} end
  if #data < 2 then return end
  local inset = linewidth / 2
  local points = {}
  for i, value in ipairs(data) do
    points[i] = {x + (i - 1) * width / (#data - 1),
      y + height - inset - (height - linewidth) * math.max(0, value) / maxvalue}
  end
  cairo_set_source_rgba(cr, utils.hex_to_rgba(args.color or '#ffffff'))
  cairo_set_line_width(cr, linewidth)
  cairo_set_line_join(cr, CAIRO_LINE_JOIN_ROUND)
  cairo_move_to(cr, points[1][1], points[1][2])
  for i=1, #points - 1 do
    local p0, p1, p2 = points[math.max(1, i - 1)], points[i], points[i + 1]
    local p3 = points[math.min(#points, i + 2)]
    -- Catmull-Rom control points, with heights clamped so the curve stays inside the area
    local c1y = math.max(y + inset, math.min(y + height - inset, p1[2] + (p2[2] - p0[2]) / 6))
    local c2y = math.max(y + inset, math.min(y + height - inset, p2[2] - (p3[2] - p1[2]) / 6))
    cairo_curve_to(cr, p1[1] + (p2[1] - p0[1]) / 6, c1y, p2[1] - (p3[1] - p1[1]) / 6, c2y, p2[1], p2[2])
  end
  cairo_stroke(cr)
end

-- Draw Checkbox
--  args.x (number): x-coordinate of the box's top left corner. Default is 0.
--  args.y (number): y-coordinate of the box's top left corner. Default is 0.
--  args.size (number): Width and height of the box. Default is 9.
--  args.checked (boolean): Set true to draw a check mark inside the box.
--  args.color (string): Color of the box in hex. Default is #ffffff.
function draw.checkbox(args)
  local x = args.x or 0
  local y = args.y or 0
  local size = args.size or 9
  local color = args.color or '#ffffff'

  cairo_set_source_rgba(cr, utils.hex_to_rgba(color))
  cairo_set_line_width(cr, 1)
  cairo_rectangle(cr, x+0.5, y+0.5, size, size)
  cairo_stroke(cr)
  if args.checked then
    cairo_set_line_width(cr, 1.5)
    cairo_move_to(cr, x+size*0.25, y+size*0.55)
    cairo_line_to(cr, x+size*0.45, y+size*0.75)
    cairo_line_to(cr, x+size*0.8, y+size*0.3)
    cairo_stroke(cr)
  end
end

-- Draw Tooltip
-- Draws a bordered box of text lines below the pointer, kept inside the window
--  x, y (number): pointer position the tooltip is placed beside
--  lines (table): lines of text to show
function draw.tooltip(x, y, lines)
  local width, height = 0, #lines * 15 + 7
  for _, line in ipairs(lines) do width = math.max(width, draw.text_width{text=line}) end
  width = math.min(width + 16, conky_window.width - 4)
  local left = math.max(2, math.min(x - width / 2, conky_window.width - 2 - width))
  local top = y + 18
  if top + height > conky_window.height - 2 then top = y - 8 - height end
  draw.rectangle{x=left, y=top, width=width, height=height, color=config.menu_bg}
  cairo_set_source_rgba(cr, utils.hex_to_rgba(config.menu_border))
  cairo_set_line_width(cr, 1)
  cairo_rectangle(cr, left+0.5, top+0.5, width-1, height-1)
  cairo_stroke(cr)
  for index, line in ipairs(lines) do
    draw.text{x=left+8, y=top+(index*15), text=line, color=config.value, maxwidth=width-16}
  end
end

-- Draw Widget Header
-- Draws a standard widget header with title and optional subtitle
--  origin (number): y-coordinate origin of the widget
--  height (number): total height of the widget
--  title (string): header title text
--  subtitle (string): optional subtitle text
--  extras (function): optional function to draw extra elements in header
--  subtitle_width (number): optional maximum subtitle width, defaults to 80
function draw.widget_header(origin, height, title, subtitle, extras, subtitle_width)
  draw.rectangle{x=0, y=origin, width=conky_window.width, height=40, color=config.header_bg}
  draw.rectangle{x=0, y=origin+40, width=conky_window.width, height=height-40, color=config.background}
  draw.text{x=10, y=origin+17, text=title, size=12, color=config.header}
  if subtitle then
    draw.text{x=10, y=origin+32, text=subtitle, maxwidth=subtitle_width or 80, color=config.subheader}
  end
  if extras then extras() end
end

-- Draw Stat Row
-- Draws a label/value row commonly used in widgets
--  y (number): y-coordinate for the row
--  label (string): left-aligned label text
--  value (string): right-aligned value text
function draw.stat_row(y, label, value)
  draw.text{x=10, y=y, text=label, color=config.label}
  draw.text{x=145, y=y, text=value, color=config.value, align='right'}
end

return draw
