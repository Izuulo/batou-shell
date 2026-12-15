-- Animations, gaps and rounding.

-- Window animations.
hl.animation({ leaf = "windows",     enabled = true, speed = 2.6666666666666665, bezier = "default" })
hl.animation({ leaf = "windowsIn",   enabled = true, speed = 2.6666666666666665, bezier = "default" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 2.6666666666666665, bezier = "default" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 2.6666666666666665, bezier = "default" })

-- Workspaces slide vertically.
hl.animation({ leaf = "workspaces",    enabled = true, speed = 2.5, bezier = "easeOutQuint", style = "slidevert" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 2.5, bezier = "easeOutQuint", style = "slidevert" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 2.5, bezier = "easeOutQuint", style = "slidevert" })

-- Gaps 3 inside / 6 outside, 4px window corners.
hl.config({
  general = {
    gaps_in = 3,
    gaps_out = 6,
  },
  decoration = {
    rounding = 4,
  },
})

-- On an ultrawide monitor (wider than 2:1), a lone tiled window is 16:9 and
-- centered instead of stretching across the whole screen. Hyprland applies the
-- ratio to the window's whole box: 2px border on each side, plus the 22px
-- hyprbars titlebar (titlebars.lua) on most windows. Firefox has no hyprbars
-- bar (its tabs are the titlebar), so it gets its own ratio. The ratio is one
-- global setting, so it follows the lone window on the ultrawide's active
-- workspace. The default tolerance (0.1) leaves ~16:9 monitors untouched.
-- Set ULTRAWIDE_CENTER = false to always let a lone window fill the screen.
local ULTRAWIDE_CENTER = true
local RATIO_TITLEBAR = { 24.54, 14.04 } -- (2450+4) : (1378+22+4) on 3440x1440
local RATIO_NO_TITLEBAR = { 25.00, 14.08 } -- (2496+4) : (1404+4)
local NO_TITLEBAR_CLASSES = { firefox = true }
local current_ratio = nil

local function set_single_window_ratio(ratio)
  if current_ratio == ratio then return end
  current_ratio = ratio
  hl.config({ layout = { single_window_aspect_ratio = ratio } })
end

-- The first monitor that is wider than 2:1, if any.
local function ultrawide()
  for _, m in ipairs(hl.get_monitors() or {}) do
    local w, h = m.width / m.scale, m.height / m.scale
    if (m.transform or 0) % 2 == 1 then w, h = h, w end
    if h > 0 and w / h > 2 then return m end
  end
end

local function update_single_window_ratio()
  if not ULTRAWIDE_CENTER then return end
  local ok, ratio = pcall(function()
    local monitor = ultrawide()
    if not monitor then return "none" end
    local workspace = hl.get_active_workspace(monitor.name)
    if not workspace then return RATIO_TITLEBAR end
    local tiled = {}
    for _, window in ipairs(workspace:get_windows() or {}) do
      if window.mapped and not window.hidden and not window.floating then
        tiled[#tiled + 1] = window
      end
    end
    if #tiled == 1 and NO_TITLEBAR_CLASSES[tiled[1].class] then return RATIO_NO_TITLEBAR end
    return RATIO_TITLEBAR
  end)
  if ok and ratio == "none" then return end
  set_single_window_ratio(ok and ratio or RATIO_TITLEBAR)
end

update_single_window_ratio()
for _, event in ipairs({
  "hyprland.start", "config.reloaded", "window.open", "window.destroy", "window.close",
  "window.move_to_workspace", "window.update_state", "window.class", "workspace.active",
  "monitor.focused", "monitor.added", "monitor.removed",
}) do
  hl.on(event, function() update_single_window_ratio() end)
end
