-- Floating viewers: Zed, zathura and swayimg always open floating, centered on
-- the monitor they open on, sized per app and never bigger than its usable area
-- (screen minus bar/reserved space, gaps_out, hyprbars titlebar and borders).
--
--   zathura  a real DIN A4 page (210 x 297 mm, from the monitor's physical size),
--            scaled down with the same ratio if that doesn't fit
--   swayimg  the image's own size and ratio; swayimg reports it from
--            ~/.config/swayimg/init.lua by calling fit_image_window() below
--   Zed      a fixed comfortable size

local GAP = 6          -- = general.gaps_out
local BORDER = 2       -- = general.border_size
local TITLEBAR = 22    -- = hyprbars bar_height (titlebars.lua)
local ZATHURA_STATUSBAR = 24 -- statusbar height in zathurarc (font 9 + 2 x 4 padding)
local IMAGE_MIN = 200  -- smallest image window side, so the titlebar stays usable
local ZED_SIZE = { x = 1440, y = 960 }

local CLASSES = {
  ["org.pwmt.zathura"] = "zathura",
  ["swayimg"] = "swayimg",
  ["dev.zed.Zed"] = "zed",
}

for class in pairs(CLASSES) do
  hl.window_rule({
    name = "float-" .. class,
    match = { class = "^" .. class:gsub("%.", "\\.") .. "$" },
    float = true,
  })
end

-- Logical size, origin and largest window content that fits on a monitor.
local function usable(monitor)
  local width, height = monitor.width / monitor.scale, monitor.height / monitor.scale
  if (monitor.transform or 0) % 2 == 1 then
    width, height = height, width
  end
  local reserved = monitor.reserved or {}
  local top = monitor.y + (reserved.top or 0)
  local left = monitor.x + (reserved.left or 0)
  width = width - (reserved.left or 0) - (reserved.right or 0)
  height = height - (reserved.top or 0) - (reserved.bottom or 0)
  return {
    left = left, top = top, width = width, height = height,
    max_w = width - 2 * GAP - 2 * BORDER,
    max_h = height - 2 * GAP - 2 * BORDER - TITLEBAR,
  }
end

-- Scale (w, h) down, keeping the ratio, until it fits in (max_w, max_h).
local function fit(w, h, max_w, max_h)
  local s = math.min(1, max_w / w, max_h / h)
  return w * s, h * s
end

local function place(window, w, h)
  local monitor = window.monitor
  if not monitor then return end
  local area = usable(monitor)
  w, h = math.floor(math.min(w, area.max_w)), math.floor(math.min(h, area.max_h))
  local selector = "address:" .. window.address
  hl.dispatch(hl.dsp.window.resize({ x = w, y = h, relative = false, window = selector }))
  hl.dispatch(hl.dsp.window.move({
    x = math.floor(area.left + (area.width - w) / 2),
    y = math.floor(area.top + (area.height - h + TITLEBAR) / 2),
    relative = false,
    window = selector,
  }))
end

local function size_zathura(window)
  local monitor = window.monitor
  local area = usable(monitor)
  local page_w, page_h
  local mm_w = monitor.physical_width or 0
  if mm_w > 0 then
    local px_per_mm = (monitor.width / monitor.scale) / mm_w
    page_w, page_h = 210 * px_per_mm, 297 * px_per_mm
  else
    -- No physical size known: as tall as fits, A4 ratio.
    page_h = area.max_h
    page_w = page_h * 210 / 297
  end
  page_w, page_h = fit(page_w, page_h, area.max_w, area.max_h - ZATHURA_STATUSBAR)
  place(window, page_w, page_h + ZATHURA_STATUSBAR)
end

-- swayimg calls this (via hyprctl eval) with its pid and the image size, on
-- startup and on every image change. It can run before or after the window
-- maps, so the size is kept per pid and applied on whichever comes last.
local image_sizes = {}

local function size_swayimg(window)
  local want = image_sizes[window.pid]
  if not want or not window.monitor then return end
  local area = usable(window.monitor)
  local w, h = fit(want.w, want.h, area.max_w, area.max_h)
  local short = math.min(w, h)
  if short < IMAGE_MIN then
    -- Tiny image: grow the window (same ratio) so it stays usable, but never
    -- past the screen; the image itself is still shown at 100%.
    w, h = fit(w * IMAGE_MIN / short, h * IMAGE_MIN / short, area.max_w, area.max_h)
  end
  place(window, w, h)
end

function fit_image_window(pid, w, h)
  if not pid or not w or not h or w <= 0 or h <= 0 then return end
  image_sizes[pid] = { w = w, h = h }
  for _, window in ipairs(hl.get_windows()) do
    if window.pid == pid and window.class == "swayimg" then
      size_swayimg(window)
    end
  end
end

hl.on("window.open", function(window)
  local kind = window and CLASSES[window.class]
  if not kind or not window.floating then return end
  if kind == "zathura" then
    size_zathura(window)
  elseif kind == "swayimg" then
    size_swayimg(window)
  elseif kind == "zed" then
    place(window, ZED_SIZE.x, ZED_SIZE.y)
  end
end)

hl.on("window.destroy", function(window)
  if window and window.class == "swayimg" then image_sizes[window.pid] = nil end
end)

-- Steam client: every Steam window (library, friends, settings, dialogs) floats.
-- Games are not matched: Proton/Steam games use class steam_app_<id> or their own class.
hl.window_rule({
  name = "float-steam",
  match = { class = "^steam$" },
  float = true,
})

-- Claude desktop app always floats.
hl.window_rule({
  name = "float-claude-desktop",
  match = { class = "^com\\.anthropic\\.Claude$" },
  float = true,
})

-- ProtonUp-Qt always floats.
hl.window_rule({
  name = "float-protonup-qt",
  match = { class = "^(net\\.davidotek\\.pupgui2|protonup-qt)$" },
  float = true,
})
