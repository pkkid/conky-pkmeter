----------------------------------
-- Author: Michael Shepanski
-- Large clock with the date below it, drawn in its own window.
----------------------------------
local config = require 'config'
local draw = require 'pkm/draw'
local menu = require 'pkm/menu'
local toggles = require 'pkm/toggles'
local utils = require 'pkm/utils'

local clock = {}
clock.title = 'Clock'

-- Draw
-- Draws the time with the date centered below it on a transparent background
function clock:draw()
  local settings = config.views.clock
  local hour24 = toggles.get('clock', 'hour24', false)
  local x = conky_window.width / 2
  local time_y = settings.time_size * 0.86
  local date_y = time_y + settings.date_size * 1.7
  draw.text{x=x, y=time_y, text=utils.format_date(hour24 and '%H:%M' or '%-I:%M'),
    font=settings.font, size=settings.time_size, bold=false, color=settings.color, align='center'}
  draw.text{x=x, y=date_y, text=utils.format_date('%B %-d, %Y'),
    font=settings.font, size=settings.date_size, bold=false, color=settings.color, align='center'}
end

-- Menu
-- Returns right click menu items to switch the time format
function clock:menu()
  return {menu.toggle('24-hour time', 'clock', 'hour24', false)}
end

return clock
