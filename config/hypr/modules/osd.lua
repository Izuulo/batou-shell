-- Media, volume and brightness keys go through the Quickshell OSD
-- (~/.config/quickshell/osd): it changes the value (Pipewire / Mpris, so
-- playerctl and brightnessctl aren't needed) and shows the on-screen display.
-- These replace the default binds in hyprland.lua.
local osd = "qs ipc call osd "

local function rebind(keys, action, opts)
  pcall(hl.unbind, keys)
  hl.bind(keys, action, opts)
end

rebind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd(osd .. "volumeUp"),       { locked = true, repeating = true })
rebind("XF86AudioLowerVolume",  hl.dsp.exec_cmd(osd .. "volumeDown"),     { locked = true, repeating = true })
rebind("XF86AudioMute",         hl.dsp.exec_cmd(osd .. "toggleMute"),     { locked = true })
rebind("XF86AudioMicMute",      hl.dsp.exec_cmd(osd .. "toggleMicMute"),  { locked = true })
rebind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(osd .. "brightnessUp"),   { locked = true, repeating = true })
rebind("XF86MonBrightnessDown", hl.dsp.exec_cmd(osd .. "brightnessDown"), { locked = true, repeating = true })
rebind("XF86AudioNext",  hl.dsp.exec_cmd(osd .. "next"),      { locked = true })
rebind("XF86AudioPause", hl.dsp.exec_cmd(osd .. "playPause"), { locked = true })
rebind("XF86AudioPlay",  hl.dsp.exec_cmd(osd .. "playPause"), { locked = true })
rebind("XF86AudioPrev",  hl.dsp.exec_cmd(osd .. "previous"),  { locked = true })

-- Caps/Num Lock: the OSD reads the lock state right after the key, instead of
-- polling the keyboard LEDs. non_consuming keeps the keys working normally.
rebind("Caps_Lock", hl.dsp.exec_cmd(osd .. "capsLock"), { non_consuming = true })
rebind("Num_Lock",  hl.dsp.exec_cmd(osd .. "numLock"),  { non_consuming = true })

-- Blur behind the OSD card; it animates itself.
hl.layer_rule({
  name = "quickshell-osd-blur",
  match = { namespace = "^quickshell-osd$" },
  blur = true,
  ignore_alpha = 0.1,
  no_anim = true,
})
