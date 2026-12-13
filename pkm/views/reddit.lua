----------------------------------
-- Rotating Reddit headlines and jokes below the clock.
----------------------------------
local settings = require('config').views.reddit
local draw = require 'pkm/draw'
local feed = require 'pkm/reddit'
local socket = require 'socket'
local utils = require 'pkm/utils'

local reddit = {title=feed.title}
local posts, pending, index, changed

-- Shuffle
-- Show each post once before repeating the batch
local function shuffle(items)
  for i = #items, 2, -1 do
    local j = math.random(i)
    items[i], items[j] = items[j], items[i]
  end
  return items
end

-- Advance
-- Wait for a rotation boundary before replacing the current batch
local function advance(step)
  if pending and step > 0 then
    posts, pending, index = shuffle(pending), nil, 1
  else
    index = (index - 1 + step) % #posts + 1
  end
  changed = socket.gettime()
end

-- Age
-- Format elapsed time in the largest applicable unit
local function age(seconds)
  local scale, unit = 60, 'minute'
  if seconds >= 86400 then scale, unit = 86400, 'day'
  elseif seconds >= 3600 then scale, unit = 3600, 'hour' end
  local n = math.max(1, math.floor(seconds / scale))
  return n..' '..unit..(n == 1 and ' ago' or 's ago')
end

-- Details
-- Show a punchline or the age and subreddit, followed by the archived score
local function details(post, now)
  local text = post.selftext
  if text == '' then text = age(now - post.created_utc)..' | '..post.subreddit end
  if post.score <= 1 then return text end  -- The archive initially reports 0 or 1
  local score = tostring(post.score):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
  return text..' | '..score..' upvotes'
end

-- Fit Line
-- Measure each line independently so a long punchline never shrinks the title
local function fit_line(text, size, minimum, color)
  local args = {text=text, font=settings.font, bold=false, size=size, color=color,
    x=settings.width/2, align='center', maxwidth=settings.width}
  local width = draw.text_width(args)
  while width > settings.width and args.size > minimum do
    args.size = math.max(minimum, math.floor(args.size * settings.width / width))
    width = draw.text_width(args)
  end
  return args
end

-- Draw Lines
-- Center the pair and keep the subtitle smaller even when the headline shrinks
local function draw_lines(title, subtitle, color)
  local headline = fit_line(title, settings.size, 18, color)
  headline.y = settings.height/2 + headline.size * 0.35
  if subtitle then
    local size = math.min(settings.subtitle_size, math.max(16, math.floor(headline.size * 0.65)))
    local caption = fit_line(subtitle, size, 16, color)
    headline.y = headline.y - caption.size * 0.8
    caption.y = settings.height/2 + headline.size * 0.8 + caption.size * 0.35
    draw.text(headline)
    draw.text(caption)
  else
    draw.text(headline)
  end
end

-- Draw
-- Fade out and back in at each one-minute change without blocking Conky
function reddit:draw()
  local now = socket.gettime()
  pending = feed.update(now) or pending
  if not posts and not pending then
    return draw_lines(feed.loading() and 'Loading Reddit…' or 'Reddit unavailable', nil, settings.color)
  end
  if not posts or now - changed >= settings.rotate_interval then advance(1) end
  local elapsed = math.max(0, now - changed)
  -- Round to the nearest quarter-second tick for three equal steps in each direction.
  local fade = math.min(elapsed, settings.rotate_interval - elapsed)
  local step = math.min(3, math.floor(fade / 0.25 + 0.5))
  local color = settings.color..string.format('%02x', step * 85)
  draw_lines(posts[index].title, details(posts[index], now), color)
end

-- Click
-- Open the displayed post on Reddit
function reddit:click(event)
  if event.button ~= 'left' or not posts then return end
  local url = 'https://www.reddit.com/comments/'..posts[index].id
  os.execute('xdg-open '..utils.shell_quote(url)..' &')
  return true
end

-- Previous Post
-- Move back one post, wrapping at the start
local function previous_post()
  advance(-1)
end

-- Next Post
-- Move forward without waiting for the timer
local function next_post()
  advance(1)
end

-- Menu
-- Browse the batch manually and restart the display timer
function reddit:menu()
  if not posts then return {} end
  return {
    {label='Previous post', action=previous_post},
    {label='Next post', action=next_post},
  }
end

return reddit
