-- Quickshell top bar (~/.config/quickshell, Batou theme).
-- Started only on Hyprland start, like hypr-dock; `qs -n` refuses a second
-- instance anyway. The config hot-reloads when its files are saved.
hl.on("hyprland.start", function()
  -- Without the qt6ct/Kvantum env from appearance.lua: Quickshell styles itself (Theme.qml).
  hl.exec_cmd("env -u QT_QPA_PLATFORMTHEME -u QT_STYLE_OVERRIDE qs -n")
end)

-- Blur behind the bar's translucent background and its popups, like the dock.
hl.layer_rule({
  name = "quickshell-bar-blur",
  match = { namespace = "^quickshell-bar$" },
  blur = true,
  blur_popups = true,
  ignore_alpha = 0.1,
})

-- Same for the wofi launcher opened from the bar's logo button.
hl.layer_rule({
  name = "wofi-blur",
  match = { namespace = "^wofi$" },
  blur = true,
  ignore_alpha = 0.1,
})

-- And for the Quickshell notification popups (~/.config/quickshell/notifications).
hl.layer_rule({
  name = "notifications-blur",
  match = { namespace = "^quickshell-notifications$" },
  blur = true,
  ignore_alpha = 0.1,
})

-- The app runner (~/.config/quickshell/runner). Its window covers the monitor
-- to catch outside clicks, so only the opaque card gets blurred; it animates
-- itself.
hl.layer_rule({
  name = "quickshell-runner-blur",
  match = { namespace = "^quickshell-runner$" },
  blur = true,
  ignore_alpha = 0.5,
  no_anim = true,
})

-- The app menu (~/.config/quickshell/appmenu); it animates itself.
hl.layer_rule({
  name = "quickshell-appmenu-blur",
  match = { namespace = "^quickshell-appmenu$" },
  blur = true,
  ignore_alpha = 0.1,
  no_anim = true,
})

-- The dock (~/.config/quickshell/dock). Its surface spans the bottom of the
-- screen, so only the opaque dock (and its menus) gets blurred.
hl.layer_rule({
  name = "quickshell-dock-blur",
  match = { namespace = "^quickshell-dock$" },
  blur = true,
  blur_popups = true,
  ignore_alpha = 0.1,
})
