-- Batou look for swayimg, same roles as ~/.config/luciole/colors.toml
-- Colors are ARGB: 0xAARRGGBB.

local surface     = 0xe6222220 -- surface @0.9, Hyprland blurs behind
local container   = 0xff262624 -- surface_container
local primary_ctr = 0xff484641 -- primary_container (selection fill)
local primary     = 0xff9a9488 -- primary / secondary (focus ring)
local on_surface  = 0xffd8d4cc
local outline     = 0xff383735

swayimg.decoration = false     -- like Luciole use_ssd: Hyprland draws the frame
swayimg.overlay = false

-- text overlay
swayimg.text.font = "JetBrainsMono Nerd Font"
swayimg.text.size = 15
swayimg.text.padding = 10
swayimg.text.color = on_surface
swayimg.text.background = 0xcc1c1c1a
swayimg.text.shadow = 0x00000000
swayimg.text.timeout = 3

-- viewer
swayimg.viewer.default_scale = "optimal"
swayimg.viewer.set_window_background(surface)
swayimg.viewer.set_image_chessboard(12, 0xff2c2b28, 0xff383735)
swayimg.viewer.mark_color = primary
swayimg.viewer.text = {
  topleft = { "{name}", "{frame.width}x{frame.height}  {sizehr}" },
  topright = { "{list.index}/{list.total}  {scale}" },
}

swayimg.slideshow.set_window_background(surface)

-- gallery (Enter toggles viewer <-> gallery)
swayimg.gallery.window_color = surface
swayimg.gallery.unselected_color = container
swayimg.gallery.selected_color = primary_ctr
swayimg.gallery.border_color = primary
swayimg.gallery.border_size = 2      -- = Hyprland border_size / Luciole focus ring
swayimg.gallery.padding_size = 6     -- = gaps_out
swayimg.gallery.selected_scale = 1.0
swayimg.gallery.thumb_size = 180
swayimg.gallery.mark_color = primary
swayimg.gallery.text = { bottomleft = { "{name}" } }

-- Window = image size (same ratio, capped to the screen). Hyprland does the
-- sizing: fit_image_window() in ~/.config/hypr/modules/floaters.lua.
local function own_pid()
  local f = io.open("/proc/self/stat")
  if not f then return nil end
  local pid = tonumber(f:read("*l"):match("^(%d+)"))
  f:close()
  return pid
end
local pid = own_pid()
local last_w, last_h

local function report_size()
  local ok, image = pcall(swayimg.viewer.get_image)
  if not ok or not image or not pid then return end
  local w, h = image.width, image.height
  if not w or not h or w <= 0 or h <= 0 or (w == last_w and h == last_h) then return end
  last_w, last_h = w, h
  os.execute(string.format(
    "hyprctl eval 'if fit_image_window then fit_image_window(%d, %d, %d) end' >/dev/null 2>&1 &",
    pid, w, h))
end

swayimg.viewer.on_image_change(report_size)
swayimg.on_initialized(report_size)

-- Navigation: opening one file loads its whole folder; Left/Right step through
-- it (Up/Down and PgUp/PgDn keep their defaults: pan / prev-next).
swayimg.imagelist.adjacent = true
swayimg.imagelist.order = "alpha"
swayimg.viewer.on_key("Left", function() swayimg.viewer.open("prev") end)
swayimg.viewer.on_key("Right", function() swayimg.viewer.open("next") end)

-- Scroll wheel zooms at the pointer; Shift+wheel or horizontal scroll pans.
swayimg.viewer.on_scroll(function(kmods, horizontal, vertical)
  if kmods == "" and vertical and vertical ~= 0 then
    local mouse = swayimg.get_mouse_pos()
    local scale = swayimg.viewer.scale
    swayimg.viewer.set_abs_scale(scale - scale * vertical / 10.0, mouse.x, mouse.y)
  else
    if kmods == "Shift" and (not horizontal or horizontal == 0) then
      horizontal, vertical = vertical, 0
    end
    local pos = swayimg.viewer.get_position()
    swayimg.viewer.set_abs_position(pos.x + math.floor((horizontal or 0) * 50),
                                    pos.y + math.floor((vertical or 0) * 50))
  end
end)

-- Double-click toggles fullscreen (swayimg has no double-click event, so two
-- left clicks within 400 ms and 8 px of each other count as one). `f` still works.
local DOUBLE_MS, DOUBLE_PX = 400, 8
local last_click = { t = 0, x = -100, y = -100 }

local function now_ms()
  local p = io.popen("date +%s%3N")
  local t = tonumber(p:read("*l")) or 0
  p:close()
  return t
end

swayimg.viewer.on_mouse("MouseLeft", function()
  local t, pos = now_ms(), swayimg.get_mouse_pos()
  if t - last_click.t <= DOUBLE_MS
      and math.abs(pos.x - last_click.x) <= DOUBLE_PX
      and math.abs(pos.y - last_click.y) <= DOUBLE_PX then
    swayimg.fullscreen = not swayimg.fullscreen
    last_click.t = 0
  else
    last_click = { t = t, x = pos.x, y = pos.y }
  end
end)
