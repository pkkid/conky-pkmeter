
config = {}
-- List of widgets to display.
-- Add, remove, reorder widgets here. Moving or hiding a widget from the right
-- click menu saves your layout to toggles.json, which then replaces this order.
-- See pkm/widgets/ for available widgets.
-- config.widgets = {'clock','openmeteo','system','nvidia','processes','networks','filesystems','nowplaying','custom'}
config.widgets = {'clock','openmeteo','todolist','system','nvidia','processes','networks','filesystems','nowplaying','discord','bambu','aiusage'}
config.default_update_interval = 2        -- Update interval for widgets (update conkyrc also)
config.snap_grid = 10                     -- Snap windows after a Super-drag (pixels, 0 to disable)

-- Theme
config.default_font = 'nunito'
config.default_font_bold = true
config.default_font_color = '#ebdbb2'
config.default_font_size = 11
config.accent = '#d79921'
config.header = '#d5c4a1'
config.subheader = '#d79921'
config.label = '#928374'
config.value = '#bdae93'
config.background = '#11111199'
config.header_bg = '#444444bb'
config.graph_bg = '#cccccc33'
config.header_graph_bg = '#cccccc11'
config.menu_bg = '#1d2021f0'
config.menu_border = '#665c54'
config.menu_hover = '#504945'
config.radius = 5                         -- Panel corner radius in pixels (0 for square)
config.border = '#44444466'               -- 1px border around the widget stack (nil for none)

-- Panels
-- Extra windows turned on from the Panels menu. Each one is drawn by
-- pkm/views/<name>.lua in its own conky process; hold Super and drag to move.
config.views = {
  clock = {
    width = 560,                          -- Window width
    height = 300,                         -- Window height
    head = 1,                             -- Monitor to open on (0 is the first, see xrandr --listmonitors)
    font = 'Merriweather',                -- Font for the time and date
    time_size = 180,                      -- Time font size
    date_size = 60,                       -- Date font size
    color = '#a89984',                    -- Text color
  },
  projects = {
    head = 0,
    height = 52,
    spacing = 32,                         -- Distance between icon centers
    icon_size = 16,                       -- Icon width and height in pixels
    update_interval = 0.05,               -- Smooth hover fades in this panel only
    pin_interval = 30,                    -- Seconds between checks for local T3 Code pins
    pin_order = {},                       -- Optional T3 titles to put first, e.g. {'scripts', 'cam-ui'}
  },
  reddit = {
    head = 1,                             -- Same monitor as the clock
    alignment = 'bottom_middle',
    gap_y = 50,
    width = 1728,                         -- 90% of a 1920px screen
    height = 136,
    font = 'Merriweather',
    size = 42,
    subtitle_size = 25,                   -- Maximum size for punchlines and post details
    color = '#a89984',
    refresh_interval = 3600,              -- Seconds between feed updates
    rotate_interval = 60,                 -- Seconds per post
    subreddits = {'news', 'technology', 'technews', 'worldnews', 'upliftingnews',
      'positive_news', 'hackernews', 'nottheonion', 'goodnews', 'boston', 'jokes', 'dadjokes'},
  },
}

-- Widgets
config.clock = {
  onclick = 'gnome-clocks',               -- Click action
  calendar = 'gnome-calendar',            -- Calendar app in the right click menu
}
config.aiusage = {
  claude = {
    enabled = true,                       -- Monitor Claude usage
    snapshot_file = '/tmp/pkmeter-claude.json',
    model_snapshot_file = '/tmp/pkmeter-claude-models.json',
    update_interval = 900,
    max_backoff_interval = 3600,
    cloud_timeout = 20,
    model_update_interval = 900,
    model_scan_timeout = 30,
  },
  codex = {
    enabled = true,                       -- Monitor Codex usage
    limit_id = 'codex',
    snapshot_file = '/tmp/pkmeter-codex.json',
    model_snapshot_file = '/tmp/pkmeter-codex-models.json',
    update_interval = 900,
    max_backoff_interval = 3600,
    cloud_timeout = 10,
    model_update_interval = 900,
    model_scan_timeout = 30,
  },
  gemini = {
    enabled = true,                       -- Monitor Gemini usage (reuses T3 Code's Antigravity login, see README)
    token_file = nil,                     -- acp_token.json path; nil finds the one T3 Code saved
    snapshot_file = '/tmp/pkmeter-gemini.json',
    update_interval = 900,
    max_backoff_interval = 3600,
    cloud_timeout = 10,
  },
  openrouter = {
    enabled = true,                       -- Show remaining OpenRouter credits
    key_file = os.getenv('HOME')..'/Private/Secrets/ai.env',  -- KEY=value file holding the API key
    key_name = 'OPENROUTER_API_KEY',      -- Key name in key_file, or the environment variable used
    snapshot_file = '/tmp/pkmeter-openrouter.json',
    update_interval = 900,
    max_backoff_interval = 3600,
    cloud_timeout = 10,
  },
  color = '#d79921',                      -- Limit bar and graph line color (gruvbox yellow)
  color_low = '#cc2414',                  -- Color for limits with under 15% remaining
  history_days = 14,                      -- Days shown in the header usage graph
  token_update_interval = 900,            -- Seconds between token graph scans
}
config.openmeteo = {
  city_name = 'Holliston',                -- Display Name (only used for display)
  latitude = 42.20,                       -- Latitude of location
  longitude = -71.42,                     -- Longitude of location
  timezone = 'America/New_York',          -- https://en.wikipedia.org/wiki/List_of_tz_database_time_zones
  wind_speed_unit = 'mph',                -- OpenMeteo windspeed unit {kmh, ms, mph, kn}
  onclick = '/usr/bin/flatpak run --branch=stable --arch=x86_64 --command=mousam io.github.amit9838.mousam', -- Click action
  update_interval = 900,                  -- Update interval to call weather api
  max_stale_seconds = 7200,               -- Keep showing old data for up to 2 hours when API updates fail
}
config.system = {
  coretempstr = 'hwmon coretemp temp 1',  -- Conky cmd to read coretemp; use the driver name or number from /sys/class/hwmon/*/name
  onclick = '/usr/bin/flatpak run --branch=stable --arch=x86_64 --command=missioncenter io.missioncenter.MissionCenter',    -- Click action
  extras = {
  --   {name='Mem Temp', device='hwmon spd5118 temp 1', unit='°C'},
  --   {name='Pump Temp', device='hwmon x53 temp 1', unit='°C'},
  --   {name='Pump Speed', device='hwmon x53 fan 1', unit=' RPM'},
  },
  cpubars_update_interval = 0.1,
  color_temp = '#cc2414'
}
config.nvidia = {
  nvidiasmi = '/usr/bin/nvidia-smi',      -- Path to nvidia-smi
  onclick = 'nvidia-settings',            -- Click action
  color_usage = '#98971a',
  color_pwrpct = '#98971a',
  color_mem = '#98971a',
  color_temp = '#cc2414'
}
config.radeon = {
  radeontop = '/usr/bin/radeontop',       -- Path to radeontop
  gpuname = 'Radeon HD 7750',             -- Name of the gpu to display (hard coded for now)
  gputemp = 'hwmon 1 temp 1',             -- Conky cmd to read gputemp (See /sys/class/hwmon/ on your pc)
  gpufreq = 'hwmon 1 freq 1',             -- Conky cmd to read gpufreq (See /sys/class/hwmon/ on your pc)
}
config.processes = {
  min_count = 6,                          -- Min number of processes to display
  max_count = 10,                         -- Max number of processes to display (max is 10)
  onclick = '/usr/bin/flatpak run --branch=stable --arch=x86_64 --command=missioncenter io.missioncenter.MissionCenter',    -- Click action
}
config.networks = {
  devices = {                             -- List of devices to display {name, device} (run ip a to list)
    {name='Ethernet', device='enp4s0'},
    {name='Nasuni VPN', device='vpn0'},
    {name='PIA', device='wgpia0'},
  },
  upspeed_color = '#cc2414',            -- Upload color for graph
  downspeed_color = '#98971a',          -- Download color for graph
  extip_url = 'https://ipinfo.io/ip',     -- URL to get external ip (https://ipinfo.io/ip, https://api.ipify.org, https://api.ipify.org)
  update_interval_extip = 900,            -- Update interval to grab external ip
  onclick = 'gnome-system-monitor -r',    -- Click action
}
config.filesystems = {
  paths = {                               -- List of filesystems to display {name, path} (run df -h to list)
    {name='Root', path='/'},
    {name='Synology', path='/media/Synology'},
  },
  onclick = 'nautilus',  -- Click action
}
config.nowplaying = {
  playerctl = '/usr/bin/playerctl',       -- Path to playerctl
  ignore_players = 'org.gnome.Showtime',  -- Ignore players (comma separated list)
  max_players = 2,                        -- Maximum number of players to display
}
config.discord = {
  token_file = os.getenv('HOME')..'/.config/pkmeter/discord-token.json',  -- Saved RPC access token
  cache_dir = '/tmp/pkmeter-discord',     -- Downloaded avatars
  check_interval = 60,                    -- Seconds between checks while not in a voice channel
  muted_color = '#cc2414',                -- Dot on muted or deafened members
  speaking_color = '#43b581',             -- Ring around the avatar of whoever is speaking
}
config.bambu = {
  name = 'Bambu P2S',                     -- Display name shown in the widget header
  host = '192.168.4.45',                  -- Printer IP or hostname on the LAN
  serial = '22E8AJ591300031',             -- Printer serial number (Settings -> WLAN)
  access_code = '9428a131',               -- LAN access code (Settings -> WLAN)
  status_file = '/tmp/bambu_status.json', -- Where pkm/utils/bambupoll.lua writes state
  thumbnail_file = '/tmp/bambu_thumb.png',-- Cached plate thumbnail (nil to disable)
  update_interval = 30,                   -- Repoll if the JSON is older than this (sec)
  min_spawn_gap = 15,                     -- Floor on how often we spawn the poller
  studio = 'flatpak run com.bambulab.BambuStudio',  -- Bambu Studio command in the right click menu
}
config.todolist = {
  file = nil,                             -- Path to markdown file (defaults to todolist.md beside conkyrc)
  onclick = 'zed',                        -- Command to open the file when clicking the header
  checked_opacity = 0.4,                  -- Opacity of checked items
  update_interval = 5,                    -- Reread the file every N seconds
}

-- Custom Widget
-- Checking Game Server Status
-- config.custom = {
--   commands = {
--     {cmd='/home/pkkid/Projects/scripts/factorio.sh status', frequency=60},
--     {cmd='/home/pkkid/Projects/scripts/hytale.sh status', frequency=60},
--   },
--   variables = {
--     {name='factorio_players', fromcmd=0, regex='Online:%s+(%d+) players', default='--'},
--     {name='factorio_uptime', fromcmd=0, regex='Uptime:%s+([%d:-]+):%d+', default='Offline'},
--     {name='factorio_memory', fromcmd=0, regex='Memory:%s+([^%s]+)', default='--'},
--     {name='hytale_players', fromcmd=1, regex='Online:%s+(%d+) players', default='--'},
--     {name='hytale_uptime', fromcmd=1, regex='Uptime:%s+([%d:-]+):%d+', default='Offline'},
--     {name='hytale_memory', fromcmd=1, regex='Memory:%s+([^%s]+)', default='--'},
--   },
--   templates = {
--     {
--       title = 'Game Servers',
--       subtitle = 'Factorio & Hytale',
--       lines = {
--         {left = 'Factorio Server', right='{factorio_uptime}'},
--         {left = '   Memory', right='{factorio_memory}'},
--         {left = '   Players', right='{factorio_players}'},
--         {},
--         {left = 'Hytale Server', right = '{hytale_uptime}'},
--         {left = '   Memory', right='{hytale_memory}'},
--         {left = '   Players', right='{hytale_players}'},
--       }
--     },
--   }
-- }

-- Set this if you want to be able to start conky without having to first be in
-- the pkmeter-conky directory. You will also need to update conkyrc.lua_load
-- setting to be an absolute path.
config.root = nil

-- Set true to draw call math.ceil on the graph and bargraph
-- heights making them easier to see at small values
config.fullpx = false

-- Work Desktop
-- Adding an entry for [<hostname>] will override
-- any configuration variables above.
config['[pkkid-laptop]'] = {
  widgets = {'clock','openmeteo','aiusage','system','processes','networks','filesystems','nowplaying','todolist'},
  system = {
    coretempstr = 'hwmon 5 temp 1',         -- Conky cmd to read coretemp (See /sys/class/hwmon/ on your pc)
    onclick = 'gnome-system-monitor -r',    -- Click action
  },
  networks = {
    devices={
      {name='Ethernet', device='enp3s0u2u4'},
      {name='Wifi', device='wlp113s0f0'},
    }
  },
  filesystems = {
    paths={
      {name='Root', path='/'}
    }
  },
  custom = {},
}

return config
