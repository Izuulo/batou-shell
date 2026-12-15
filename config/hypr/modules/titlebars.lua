-- Titlebars (hyprbars plugin, built with hyprpm): bars on tiled windows too, 22px, with a button
-- to float/tile. Colours from the Batou theme. Everything is guarded, because
-- the plugin is only loaded once `hyprpm reload` has run at login.

local BAR_HEIGHT = 22
local BUTTON_SIZE = 20

-- Tile a floating window, or float a tiled one. A window can come loose as tall
-- as the screen, with its titlebar (and this toggle) out of reach, so one that
-- does is shrunk to 80% and centered. Global so the bar button can call it.
-- Without an address it acts on the focused window (upstream hyprbars has no
-- %WINDOW% placeholder; clicking a bar focuses its window first).
function toggle_tiling(address)
  if not address then
    local active = hl.get_active_window()
    if not active then return end
    address = active.address
  end
  local selector = "address:" .. address
  hl.dispatch(hl.dsp.window.float({ action = "toggle", window = selector }))

  local window = hl.get_window(selector)
  local monitor = window and window.monitor
  if not monitor or not window.floating or (window.fullscreen or 0) ~= 0 then
    return
  end

  local width, height = monitor.width / monitor.scale, monitor.height / monitor.scale
  if (monitor.transform or 0) % 2 == 1 then
    width, height = height, width
  end
  local reserved = monitor.reserved or {}
  local top = monitor.y + (reserved.top or 0)
  height = height - (reserved.top or 0) - (reserved.bottom or 0)
  if window.at.y - BAR_HEIGHT >= top and window.at.y + window.size.y <= top + height then
    return
  end

  local w = math.floor(math.min(window.size.x, width * 0.8))
  local h = math.floor(math.min(window.size.y, height * 0.8))
  hl.dispatch(hl.dsp.window.resize({ x = w, y = h, relative = false, window = selector }))
  hl.dispatch(hl.dsp.window.move({
    x = math.floor(monitor.x + (width - w) / 2),
    y = math.floor(top + (height - h + BAR_HEIGHT) / 2),
    relative = false,
    window = selector,
  }))
end

local bars = hl.plugin and hl.plugin.hyprbars
if bars then
  hl.config({
    plugin = {
      hyprbars = {
        bar_height = BAR_HEIGHT,
        bar_color = "rgb(121212)",          -- Batou background
        ["col.text"] = "rgb(a4a4a4)",       -- Batou foreground
        bar_text_font = "JetBrainsMono Nerd Font",
        bar_text_size = 11,
        bar_text_align = "center",
        bar_part_of_window = true,
        bar_precedence_over_border = true,
        bar_padding = 8,
        bar_button_padding = 6,
        icon_on_hover = false, -- icons always visible
        inactive_button_color = "rgba(00000000)",
        on_double_click = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']],
      },
    },
  })

  -- Buttons, right to left: close, maximize, float/tile, as Nerd Font icons
  -- (Material Design window-close / -maximize / -restore) on a transparent
  -- background. They need JetBrainsMono Nerd Font to be installed before
  -- Hyprland starts; otherwise they render as boxes.
  bars.add_button({
    bg_color = "rgba(00000000)", fg_color = "rgb(e19e74)", size = BUTTON_SIZE, icon = "󰖭",
    action = [[hyprctl dispatch 'hl.dsp.window.close()']],
  })
  bars.add_button({
    bg_color = "rgba(00000000)", fg_color = "rgb(a4a4a4)", size = BUTTON_SIZE, icon = "󰖯",
    action = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']],
  })
  bars.add_button({
    bg_color = "rgba(00000000)", fg_color = "rgb(a4a4a4)", size = BUTTON_SIZE, icon = "󰖲",
    action = [[hyprctl eval 'toggle_tiling()']],
  })

  -- Firefox draws its tab bar as the titlebar (browser.tabs.inTitlebar = 1 in
  -- its user.js), so it gets no bar on top.
  hl.window_rule({ match = { class = "^firefox$" }, ["hyprbars:no_bar"] = true })
end
