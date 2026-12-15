-- Exposé / workspace overview: the HyprExpo
-- plugin (github.com/sandwichfarm/hyprexpo), installed and built with hyprpm.
-- After a Hyprland upgrade, rebuild it with: hyprpm update

-- Load hyprpm-managed plugins at login.
hl.on("hyprland.start", function()
  -- Reload the config once the plugins are in, so their guarded settings apply.
  hl.exec_cmd("sh -c 'hyprpm reload -n && hyprctl reload'")
end)

-- SUPER + TAB opens/closes the overview. Click a workspace (or
-- drag a window preview onto one); Escape cancels.
hl.bind("SUPER + TAB", function()
  if hl.plugin and hl.plugin.hyprexpo then
    hl.plugin.hyprexpo.expo("toggle")
  end
end)
