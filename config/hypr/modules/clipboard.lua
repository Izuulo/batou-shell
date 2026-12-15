-- Clipboard history (cliphist) and capture tools.
--   SUPER + SHIFT + V   clipboard history panel (~/.config/quickshell/clipboard)
--                       (SUPER + V stays the float toggle)
--   SUPER + SHIFT + S   region screenshot (bindings.lua)
--   Print               screenshot of the focused monitor
--   SUPER + Print       region screenshot, annotate in satty
--   SUPER + SHIFT + C   colour picker (hex copied)
-- Screenshots: ~/.local/bin/capture, saved to ~/Pictures/Screenshots and copied.

local function rebind(keys, action, opts)
  pcall(hl.unbind, keys)
  hl.bind(keys, action, opts)
end

hl.on("hyprland.start", function()
  hl.exec_cmd("wl-paste --type text --watch cliphist store")
  hl.exec_cmd("wl-paste --type image --watch cliphist store")
end)

local capture = os.getenv("HOME") .. "/.local/bin/capture "

rebind("SUPER + SHIFT + V", hl.dsp.exec_cmd("qs ipc call clipboard toggle"))
rebind("Print",             hl.dsp.exec_cmd(capture .. "full"))
rebind("SUPER + Print",     hl.dsp.exec_cmd(capture .. "annotate"))
rebind("SUPER + SHIFT + C", hl.dsp.exec_cmd(capture .. "pick"))

-- Blur behind the clipboard card. Its window covers the monitor to catch
-- outside clicks, so only the opaque card gets blurred; it animates itself.
hl.layer_rule({
  name = "quickshell-clipboard-blur",
  match = { namespace = "^quickshell-clipboard$" },
  blur = true,
  ignore_alpha = 0.5,
  no_anim = true,
})
