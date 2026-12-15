-- Removable drives: udiskie mounts them, shows a tray icon and opens Luciole
-- (~/.config/udiskie/config.yml). Password prompts go to the Quickshell polkit agent.
hl.on("hyprland.start", function()
  hl.exec_cmd("udiskie")
end)
