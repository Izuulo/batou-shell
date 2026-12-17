-- Omarchy shell plugins without Omarchy, hosted by a small separate
-- Quickshell config: ~/.local/share/omarchy-plugins-shell
--   expose.window-overview  Exposé: SUPER+TAB (modules/expose.lua), top-left
--                           hot corner, 4-finger swipe up/down
--   renanmt.switch-magic    ALT+TAB, ALT+SHIFT+TAB, CTRL+ALT+TAB, ALT+SUPER+TAB.
--                           It registers these itself at runtime (hyprctl eval)
--                           and re-registers them after every config reload, so
--                           nothing here binds them. Settings: ~/.config/omarchy/shell.json
-- The plugins themselves live in ~/.config/omarchy/plugins/<id> (install.sh
-- fetches them and applies local/share/omarchy-plugins-shell/patch-plugins.py).
-- Started only on Hyprland start like the bar; -n refuses a second instance.
-- Restart by hand:
--   pkill -f 'qs -n -p .*omarchy-plugins-shell'; setsid qs -n -p ~/.local/share/omarchy-plugins-shell &
hl.on("hyprland.start", function()
  hl.exec_cmd("env -u QT_QPA_PLATFORMTHEME -u QT_STYLE_OVERRIDE qs -n -p " .. os.getenv("HOME") .. "/.local/share/omarchy-plugins-shell")
end)
