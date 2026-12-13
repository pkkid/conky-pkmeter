----------------------------------
-- Public Reddit posts for the Reddit Quotes panel.
----------------------------------
local json = require 'pkm/json'
local settings = require('config').views.reddit
local utils = require 'pkm/utils'

local reddit = {title='Reddit Quotes'}
local directory = (os.getenv('XDG_CACHE_HOME') or os.getenv('HOME')..'/.cache')..'/pkmeter'
local cache = directory..'/reddit.json'
local endpoint = 'https://arctic-shift.photon-reddit.com/api/posts/search'..
  '?after=1d&fields=id,title,selftext,score,created_utc,url,over_18&subreddit='
local next_check, updated, polling = 0

-- Clean Text
-- Collapse whitespace and decode the entities commonly found in Reddit posts
local function clean(text)
  text = text:gsub('&#x200[Bb];', ''):gsub('&lt;', '<'):gsub('&gt;', '>'):gsub('&amp;', '&')
  return utils.trim(text:gsub('%s+', ' '))
end

-- Accept Post
-- Apply NewTab's length and link filters and keep punchlines for the joke feeds
local function accept(post, jokes)
  if type(post) ~= 'table' or post.over_18 or type(post.id) ~= 'string'
      or not post.id:match('^%w+$') or type(post.title) ~= 'string'
      or type(post.created_utc) ~= 'number' or type(post.url) ~= 'string' then return false end
  local title = clean(post.title)
  local body = type(post.selftext) == 'string' and clean(post.selftext) or ''
  local domain = post.url:match('^https?://([^/]+)') or ''
  if title == '' or title == '[removed]' or title == '[deleted]'
      or (utf8.len(title) or 151) > 150 or (utf8.len(body) or 101) > 100
      or body == '[removed]' or body == '[deleted]' or domain == 'i.redd.it'
      or domain:find('imgur.com', 1, true) then return false end
  if jokes then
    if utf8.len(body) < 5 then return false end
  elseif domain:match('reddit%.com$') and post.url:find('/comments/', 1, true) then
    return false
  end
  post.title, post.selftext, post.score = title, body, tonumber(post.score) or 0
  post.url, post.over_18 = nil, nil
  return true
end

-- Higher Score
-- Prefer the most popular posts in each community
local function higher_score(a, b)
  return a.score > b.score
end

-- Fetch
-- Select each community's highest scoring recent posts from the public archive
local function fetch(name, posts, limit)
  if not name:match('^[%w_]+$') then return end
  local url = endpoint..name..'&limit='..limit
  local handle = io.popen('curl -fsS --max-time 12 '..utils.shell_quote(url))
  if not handle then return end
  local data = handle:read('a')
  if not handle:close() then return end
  local ok, response = pcall(json.decode, data)
  if not ok or type(response) ~= 'table' or type(response.data) ~= 'table' then return end
  local selected = {}
  for _, post in ipairs(response.data) do
    if accept(post, name == 'jokes' or name == 'dadjokes') then
      post.subreddit = name
      table.insert(selected, post)
    end
  end
  table.sort(selected, higher_score)
  for i = 1, math.min(#selected, name == 'boston' and 10 or 15) do
    table.insert(posts, selected[i])
  end
  return true
end

-- Read
-- Ignore missing or corrupt snapshots so the panel can fetch a new one
function reddit.read()
  local handle = io.open(cache, 'r')
  if not handle then return end
  local ok, data = pcall(json.decode, handle:read('a'))
  handle:close()
  if ok and type(data) == 'table' and type(data.posts) == 'table' and #data.posts > 0
      and type(data.updated) == 'number' then return data end
end

-- Save
-- Replace the snapshot only after the complete JSON has been written
local function save(posts, updated)
  local handle = io.open(cache..'.tmp', 'w')
  if not handle then return end
  local written = handle:write(json.encode{posts=posts, updated=updated})
  if handle:close() and written then os.rename(cache..'.tmp', cache) end
end

-- Refresh
-- Publish the first available posts on a cold start, then the whole batch
function reddit.refresh()
  os.execute('mkdir -p '..utils.shell_quote(directory))
  local posts, retry, initial = {}, {}, not reddit.read()
  for _, name in ipairs(settings.subreddits) do
    if not fetch(name, posts, 50) then table.insert(retry, name) end
    if initial and #posts > 0 then
      save(posts, 0)
      initial = false
    end
  end
  -- The archive sometimes times out on larger queries. Retry only missed feeds.
  for _, name in ipairs(retry) do fetch(name, posts, 15) end
  if #posts > 0 then save(posts, os.time()) end
end

-- Update
-- Fetch in a separate Lua process and only check the file while waiting for it
function reddit.update(now)
  if now < next_check then return end
  local snapshot = reddit.read()
  if snapshot and snapshot.updated + settings.refresh_interval > now then
    next_check = snapshot.updated + settings.refresh_interval
    polling = nil
  elseif polling and now >= polling then
    polling, next_check = nil, now + 300
  else
    if not polling then
      polling = now + 25 * #settings.subreddits + 5
      os.execute('cd '..utils.shell_quote(pkmeter.ROOT)..
        [[ && lua -e 'require("pkm/reddit").refresh()' >/dev/null 2>&1 &]])
    end
    next_check = now + 2
  end
  if snapshot and snapshot.updated ~= updated then
    updated = snapshot.updated
    return snapshot.posts
  end
end

-- Loading
-- Distinguish a pending first download from an unavailable feed
function reddit.loading()
  return polling ~= nil
end

return reddit
