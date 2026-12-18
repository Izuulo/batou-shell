-- Batou theme (github.com/HANCORE-linux/omarchy-batou-theme, MIT). Loaded
-- before looknfeel.lua, so the gaps/rounding there override the theme's.

local activeBorderColor = "rgba(9a9488ee)"

hl.config({
  general = {
    col = {
      active_border = activeBorderColor,
    },
    gaps_in = 2,
    gaps_out = 2,
    border_size = 2,
  },
  group = {
    col = {
      border_active = activeBorderColor,
    },
  },
  decoration = {
    rounding = 0,
    shadow = {
      enabled = true,
      render_power = 3,
      range = 16,
      color = "rgba(00000052)",
    },
    blur = {
      enabled = true,
      size = 3,
      passes = 2,
    },
  },
})

hl.window_rule({
  opacity = "1.0 override",
  no_dim = true,
  match = {
    class = "^(code|VSCode|VSCodium)$",
  },
})
hl.window_rule({
  opacity = "1.0 override",
  no_dim = true,
  match = {
    class = "^(chromium|Chromium|google-chrome|Brave|brave-browser)$",
  },
})

-- Wallpaper. hyprpaper reads ~/.config/hypr/hyprpaper.conf, with __HOME__ filled in here (into the runtime dir), so
-- the repo's copy can be linked as it is.
hl.on("hyprland.start", function()
  local home = os.getenv("HOME")
  local src = io.open(home .. "/.config/hypr/hyprpaper.conf", "r")
  if not src then return hl.exec_cmd("hyprpaper") end
  local conf = src:read("*a"):gsub("__HOME__", home)
  src:close()
  local path = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/batou-hyprpaper.conf"
  local out = io.open(path, "w")
  if not out then return hl.exec_cmd("hyprpaper") end
  out:write(conf)
  out:close()
  hl.exec_cmd("hyprpaper -c " .. path)
end)
