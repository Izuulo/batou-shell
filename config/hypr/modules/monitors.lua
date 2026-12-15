-- Monitors. The default below uses every connected monitor at its preferred
-- mode, placed automatically. Run `hyprctl monitors` to see connector names
-- and modes, then pin them here, e.g. for a high-refresh ultrawide plus a
-- second screen to its right:
--
--   hl.monitor({ output = "DP-1", mode = "3440x1440@240", position = "0x0",    scale = 1 })
--   hl.monitor({ output = "DP-2", mode = "1920x1080@144", position = "3440x0", scale = 1 })
--
-- See https://wiki.hypr.land/configuring/core/monitors/
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
