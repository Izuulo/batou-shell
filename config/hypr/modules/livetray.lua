-- Live tray: a special workspace for always-running apps (chat, music, mail),
-- tiled like a normal workspace. SUPER + ` (the key left of 1) toggles it;
-- the 特 button in the bar does the same. Add your apps to `apps` below: they
-- start straight into the tray at login and are restarted when you open it.

local TRAY = "special:livetray"
local share = 0.5
local box = 2

-- The apps that live in the tray: window class pattern and launch command.
-- `name` is the class in lower case, for checking whether it already runs
-- (hl.get_windows compares classes literally, not as a regex).
local apps = {
  -- Examples:
  -- { class = "^signal$", name = "signal", cmd = "signal-desktop" },
  -- { class = "^thunderbird$", name = "thunderbird", cmd = "thunderbird" },
}

-- Their windows always open in the tray, without pulling it on screen.
for _, app in ipairs(apps) do
  hl.window_rule({ match = { class = app.class }, workspace = TRAY .. " silent" })
end

-- Start whichever of them is not running yet, straight into the tray. Launched
-- without uwsm-app so the exec rule can follow the process to its window.
local function launch_missing()
  local running = {}
  for _, window in ipairs(hl.get_windows()) do
    if window.class then
      running[window.class:lower()] = true
    end
  end
  for _, app in ipairs(apps) do
    if not running[app.name] then
      hl.exec_cmd(app.cmd, { workspace = TRAY .. " silent" })
    end
  end
end

hl.on("hyprland.start", launch_missing)

-- Toggle the tray, restarting any app that was closed in the meantime.
-- Global so the bar widget (SpecialWorkspace.qml) can run the same thing
-- with `hyprctl eval 'livetray_toggle()'`.
function livetray_toggle()
  launch_missing()
  hl.dispatch(hl.dsp.workspace.toggle_special("livetray"))
end
-- code:49 is the key left of 1 (` on US layouts; the character differs per layout).
hl.bind("SUPER + code:49", livetray_toggle)
hl.bind("SUPER + SHIFT + code:49", hl.dsp.window.move({ workspace = TRAY, follow = false }))

-- Dimmed and blurred behind it while open. Otherwise it is laid out like any
-- other workspace: normal gaps, borders and tiling (no Quake drop-down panel).
hl.config({
  decoration = {
    dim_special = 0.6,
    blur = {
      special = true,
    },
  },
})
