-- Exposé: the Omarchy shell plugin expose.window-overview
-- (github.com/kristofferr/omarchy-expose). It runs in the separate Quickshell
-- instance ~/.local/share/omarchy-plugins-shell (started by
-- modules/omarchy-plugins.lua) and listens for this Hyprland custom event itself.

-- Load hyprpm-managed plugins (hyprbars titlebars) at login.
hl.on("hyprland.start", function()
  -- Reload the config once the plugins are in, so their guarded settings apply.
  hl.exec_cmd("sh -c 'hyprpm reload -n && hyprctl reload'")
end)

-- SUPER + TAB toggles Exposé (same bind as on Omarchy). Also over IPC:
--   qs -p ~/.local/share/omarchy-plugins-shell ipc call expose toggle
pcall(hl.unbind, "SUPER + TAB")
hl.bind("SUPER + TAB", hl.dsp.event("expose.window-overview:toggle"), { description = "Exposé" })
