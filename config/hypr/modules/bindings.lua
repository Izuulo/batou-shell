-- Keybindings. Each rebind is hl.unbind + hl.bind, so these replace the
-- defaults in hyprland.lua. Apps that aren't installed simply do nothing.

local function rebind(keys, action, opts)
  pcall(hl.unbind, keys)
  hl.bind(keys, action, opts)
end

-- Focus the app's window if it is running, otherwise launch it.
-- `class` is the exact window class, compared case-insensitively.
local function focus_or_launch(class, cmd)
  return function()
    for _, window in ipairs(hl.get_windows() or {}) do
      if window.class and window.class:lower() == class:lower() then
        hl.dispatch(hl.dsp.focus({ window = "address:" .. window.address }))
        return
      end
    end
    hl.exec_cmd(cmd)
  end
end

-- SUPER + W closes the focused window (SUPER + Q too, below).
rebind("SUPER + W", hl.dsp.window.close())

-- New browser window (Firefox).
rebind("SUPER + B", hl.dsp.exec_cmd("firefox --new-window"))

-- Apps: open them, or focus them if they're already running. Add your own:
--   rebind("SUPER + SHIFT + M", focus_or_launch("<window class>", "<command>"))
rebind("SUPER + SHIFT + ALT + E", hl.dsp.exec_cmd("xdg-open mailto:"))

-- Claude desktop on SUPER + C (replaces the default close-window bind).
rebind("SUPER + C", focus_or_launch("com.anthropic.Claude", "claude-desktop"))

-- File manager: Luciole.
local file_manager = "luciole"
rebind("SUPER + E",         hl.dsp.exec_cmd(file_manager))
rebind("SUPER + SHIFT + F", hl.dsp.exec_cmd(file_manager))

-- SUPER + scroll: see workspaces.lua (per-monitor workspace ranges).

-- Toggle floating/tiling: SUPER + V or SUPER + T.
rebind("SUPER + V", hl.dsp.window.float({ action = "toggle" }))
rebind("SUPER + T", hl.dsp.window.float({ action = "toggle" }))

-- Region screenshot: saved to ~/Pictures/Screenshots and copied.
local screenshot = [[sh -c 'd=~/Pictures/Screenshots; mkdir -p "$d"; f="$d/screenshot-$(date +%Y-%m-%d_%H-%M-%S).png"; grim -g "$(slurp)" "$f" && wl-copy < "$f"']]
rebind("SUPER + SHIFT + S", hl.dsp.exec_cmd(screenshot))
-- Also on a spare key, e.g. for keyboards with a dedicated screenshot key:
-- rebind("Page_Up", hl.dsp.exec_cmd(screenshot))

-- Terminal on SUPER + RETURN.
rebind("SUPER + RETURN", hl.dsp.exec_cmd("kitty"))
-- Claude Code in kitty (no permission prompts) on SUPER + SHIFT + RETURN.
rebind("SUPER + SHIFT + RETURN", hl.dsp.exec_cmd("kitty --directory ~ " .. os.getenv("HOME") .. "/.local/bin/claude --dangerously-skip-permissions"))

-- App menu (~/.config/quickshell/appmenu): tap SUPER on its own (fires on
-- release, so SUPER + key combos don't trigger it). Same as the bar's logo
-- button; a second tap closes it.
rebind("SUPER + Super_L", hl.dsp.exec_cmd("qs ipc call appmenu toggle"), { release = true })

-- App runner (~/.config/quickshell/runner): SUPER + SPACE, or SUPER + R.
local runner = "qs ipc call runner toggle"
rebind("SUPER + SPACE", hl.dsp.exec_cmd(runner))
rebind("SUPER + R", hl.dsp.exec_cmd(runner))

-- SUPER + Q closes the focused window (SUPER + W still does too); the
-- terminal stays on SUPER + RETURN.
rebind("SUPER + Q", hl.dsp.window.close())

-- Power menu (suspend / log out / reboot / shut down): the runner's power
-- mode. Reboot and shut down ask for a second Enter.
rebind("SUPER + Escape", hl.dsp.exec_cmd("qs ipc call runner power"))

-- App menu (the logo button's menu: categories, favourites, power).
rebind("SUPER + A", hl.dsp.exec_cmd("qs ipc call appmenu toggle"))
