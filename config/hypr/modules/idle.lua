-- Idle and lock. hypridle (~/.config/hypr/hypridle.conf) runs as the
-- systemd user service hypridle.service under uwsm's graphical-session.target;
-- it only turns the screens off after 10 minutes (no dim, lock or suspend).

-- Anything fullscreen (videos, games, presentations) keeps the screens on.
hl.window_rule({
  name = "idle-inhibit-fullscreen",
  match = { class = ".*" },
  idle_inhibit = "fullscreen",
})

-- Games keep the screens on even windowed (controller-only play sends no
-- input Hyprland sees).
hl.window_rule({
  name = "idle-inhibit-games",
  match = { class = "^(steam_app_.*|gamescope)$" },
  idle_inhibit = "always",
})

-- SUPER + L locks the screen (hyprlock, ~/.config/hypr/hyprlock.conf).
pcall(hl.unbind, "SUPER + L")
hl.bind("SUPER + L", hl.dsp.exec_cmd("pidof hyprlock || hyprlock"))
