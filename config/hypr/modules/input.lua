-- Keyboard and mouse.

-- Keyboard layout. install.sh fills these in from `localectl` (X11 layout and
-- variant); if they are still placeholders, US is used. Examples:
-- "us" + "intl", "gb" + "", "fr" + "azerty".
local KB_LAYOUT = "__KB_LAYOUT__"
local KB_VARIANT = "__KB_VARIANT__"
if KB_LAYOUT:match("^__") then KB_LAYOUT = "us" end
if KB_VARIANT:match("^__") then KB_VARIANT = "" end

hl.config({
  input = {
    kb_layout = KB_LAYOUT,
    kb_variant = KB_VARIANT,
    numlock_by_default = true,
  },
})

-- Mouse like Windows with "Enhance pointer precision" off: no acceleration.
-- sensitivity is -1.0 .. 1.0 (0 = unchanged).
hl.config({
  input = {
    accel_profile = "flat",
    sensitivity = 0,
  },
})

-- Dragging a tiled or fullscreen window keeps the pointer where it grabbed it,
-- instead of jumping to the window's center.
hl.config({ binds = { drag_center_window = false } })
