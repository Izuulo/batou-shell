-- Audio: pavucontrol (opened from the Quickshell volume mixer's
-- "Sound settings…" row) floats, centered, at a comfortable size.
hl.window_rule({
  name = "float-pavucontrol",
  match = { class = "^(org\\.pulseaudio\\.pavucontrol|pavucontrol)$" },
  float = true,
  size = "900 640",
  center = true,
})
