-- A fixed set of workspaces per monitor, for any number of monitors: monitors
-- are ordered left to right (then top to bottom) and each gets the next
-- WORKSPACES_PER_MONITOR numbers. With two monitors and 3 each, the left one
-- has 1-3 and the right one 4-6. They're persistent, so the bar always shows
-- all of them on each monitor (dimmed when empty).
local WORKSPACES_PER_MONITOR = 3

local function sorted_monitors()
  local list = {}
  for _, m in ipairs(hl.get_monitors() or {}) do
    if m.enabled ~= false and not m.is_mirror then list[#list + 1] = m end
  end
  table.sort(list, function(a, b)
    if a.x ~= b.x then return a.x < b.x end
    return a.y < b.y
  end)
  return list
end

-- monitor name -> { first, last }
local function ranges()
  local r = {}
  for i, m in ipairs(sorted_monitors()) do
    local first = (i - 1) * WORKSPACES_PER_MONITOR + 1
    r[m.name] = { first = first, last = first + WORKSPACES_PER_MONITOR - 1 }
  end
  return r
end

local current = ranges()
for name, r in pairs(current) do
  for id = r.first, r.last do
    hl.workspace_rule({
      workspace = tostring(id),
      monitor = name,
      persistent = true,
      default = id == r.first,
    })
  end
end

-- Monitors that appear after the config was read (at login, hotplug) get
-- their workspaces by re-reading the config once things have settled.
local function layout_signature()
  local parts = {}
  for _, m in ipairs(sorted_monitors()) do parts[#parts + 1] = m.name end
  return table.concat(parts, ",")
end
local loaded_with = layout_signature()
for _, event in ipairs({ "monitor.added", "monitor.removed" }) do
  hl.on(event, function()
    hl.timer(function()
      if layout_signature() ~= loaded_with then hl.exec_cmd("hyprctl reload") end
    end, { timeout = 1000, type = "oneshot" })
  end)
end

-- SUPER + scroll: step through the focused monitor's workspaces, wrapping
-- around (scroll down = next). Empty workspaces count too.
local function step(dir)
  return function()
    local mon = hl.get_active_monitor()
    local r = mon and ranges()[mon.name]
    if not r then return end
    local ws = mon.active_workspace
    local id = ws and ws.id or r.first
    if id < r.first or id > r.last then id = r.first - dir end
    local count = r.last - r.first + 1
    local next_id = r.first + (id - r.first + dir) % count
    hl.dispatch(hl.dsp.focus({ workspace = next_id }))
  end
end

local function rebind(keys, action, opts)
  pcall(hl.unbind, keys)
  hl.bind(keys, action, opts)
end

rebind("SUPER + mouse_down", step(1))
rebind("SUPER + mouse_up", step(-1))

-- SUPER (+ SHIFT) + number keys only go to workspaces that exist.
local total = 0
for _ in pairs(current) do total = total + WORKSPACES_PER_MONITOR end
if total > 0 then
  for i = total + 1, 10 do
    local key = tostring(i % 10)
    pcall(hl.unbind, "SUPER + " .. key)
    pcall(hl.unbind, "SUPER + SHIFT + " .. key)
  end
end
