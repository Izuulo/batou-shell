pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

// Dock state shared by the docks on every screen: the pinned list (persisted
// to ~/.local/state/quickshell/dock-pinned.json, seeded once from hypr-dock's
// pinned file), the running apps grouped by desktop entry, focus recency and
// the actions (launch, focus, cycle, close, pin).
Singleton {
  id: root

  // ---- Persistence -------------------------------------------------------

  readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/quickshell"
  readonly property string hyprDockPinned: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/hypr-dock/pinned"
  readonly property var pinned: store.loadedOnce ? adapter.pinned : []

  FileView {
    id: store
    property bool loadedOnce: false
    path: root.stateDir + "/dock-pinned.json"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: loadedOnce = true
    onSaveFailed: e => console.warn("dock: could not save pinned apps:", FileViewError.toString(e))
    onLoadFailed: err => {
      if (err === FileViewError.FileNotFound) seed.preload = true
      else loadedOnce = true
    }
    adapter: JsonAdapter {
      id: adapter
      property var pinned: []
    }
  }

  // First run only: take over hypr-dock's pinned list.
  FileView {
    id: seed
    path: root.hyprDockPinned
    preload: false
    printErrors: false
    onLoaded: root.writePinned(text().split("\n").map(s => s.trim()).filter(s => s !== ""))
    onLoadFailed: root.writePinned([])
  }

  function writePinned(list) {
    const seen = {}
    const out = []
    for (const id of list) {
      const k = keyFor(id)
      if (seen[k]) continue
      seen[k] = true
      out.push(id)
    }
    adapter.pinned = out
    store.loadedOnce = true
    store.writeAdapter()
  }

  function isPinned(key) { return pinned.some(p => keyFor(p) === key) }
  function pin(app) { if (!isPinned(app.key)) writePinned([...pinned, app.entry ? app.entry.id : app.id]) }
  function unpin(app) { writePinned(pinned.filter(p => keyFor(p) !== app.key)) }
  function togglePin(app) { if (app.pinned) unpin(app); else pin(app) }
  function pinId(id) { if (id && !isPinned(keyFor(id))) writePinned([...pinned, id]) }
  function unpinId(id) { const k = keyFor(id); writePinned(pinned.filter(p => keyFor(p) !== k)) }

  function movePinned(from, to) {
    if (from === to || from < 0 || from >= pinned.length) return
    const list = [...pinned]
    const [it] = list.splice(from, 1)
    list.splice(Math.max(0, Math.min(to, list.length)), 0, it)
    writePinned(list)
  }

  // ---- Desktop entry lookup ----------------------------------------------

  // Window classes that don't match their .desktop file by id or StartupWMClass.
  readonly property var aliases: ({
    "code": "code-oss", "code-url-handler": "code", "codium": "codium",
    "google-chrome": "google-chrome", "chromium-browser": "chromium",
    "org.wezfurlong.wezterm": "org.wezfurlong.wezterm",
    "telegramdesktop": "org.telegram.desktop", "discord": "discord",
    "steam": "steam", "jetbrains-idea": "intellij-idea-ultimate-edition",
    "thunar": "thunar", "nautilus": "org.gnome.Nautilus"
  })

  property var _cache: ({})
  property var _iconCache: ({})
  readonly property var _apps: DesktopEntries.applications.values
  on_AppsChanged: { _cache = {}; _iconCache = {}; _appsSig = ""; scheduleRebuild() }

  function _lookup(id) {
    const l = id.toLowerCase()
    let e = DesktopEntries.heuristicLookup(id)
    if (e) return e
    if (aliases[l]) { e = DesktopEntries.heuristicLookup(aliases[l]); if (e) return e }
    const apps = _apps
    const base = s => (s || "").split("/").pop().toLowerCase()
    const strip = l.replace(/(-bin|-git|-wayland|\.exe)$/, "")
    return apps.find(a => a.id.toLowerCase().endsWith("." + l))
        || apps.find(a => a.id.toLowerCase() === strip)
        || apps.find(a => !a.noDisplay && a.command.length > 0 && base(a.command[0]) === l)
        || apps.find(a => !a.noDisplay && a.name.toLowerCase() === l)
        || apps.find(a => a.id.toLowerCase().split(".").pop() === l)
        || null
  }

  function entryFor(id) {
    if (!id) return null
    const l = id.toLowerCase()
    if (l in _cache) return _cache[l]
    const e = _lookup(id)
    _cache[l] = e
    return e
  }

  function keyFor(id) {
    const e = entryFor(id)
    return (e ? e.id : id).toLowerCase()
  }

  function iconFor(app) {
    const c = _iconCache[app.key]
    if (c !== undefined) return c
    return _iconCache[app.key] = _iconLookup(app)
  }

  function _iconLookup(app) {
    const name = app.entry && app.entry.icon ? app.entry.icon : app.id
    if (name.startsWith("/")) return "file://" + name
    const p = Quickshell.iconPath(name, true)
    if (p !== "") return p
    const q = Quickshell.iconPath(app.id.toLowerCase(), true)
    return q !== "" ? q : Quickshell.iconPath("application-x-executable", "applications-other")
  }

  // ---- Running windows -----------------------------------------------------

  function classOf(t) {
    if (t.wayland && t.wayland.appId) return t.wayland.appId
    const o = t.lastIpcObject
    return o ? (o["class"] || o.initialClass || "") : ""
  }

  // Focus recency: address -> tick (higher = more recent).
  property var _recent: ({})
  property int focusTick: 0
  readonly property var activeToplevel: Hyprland.activeToplevel
  onActiveToplevelChanged: { if (activeToplevel) { _recent[activeToplevel.address] = ++_tickSrc; focusTick++ } scheduleRebuild() }
  readonly property var waylandActive: ToplevelManager.activeToplevel
  onWaylandActiveChanged: scheduleRebuild()
  onPinnedChanged: scheduleRebuild()
  property int _tickSrc: 1000000

  function recency(t) {
    const r = _recent[t.address]
    if (r !== undefined) return r
    const o = t.lastIpcObject
    return o && o.focusHistoryID !== undefined ? 1000 - o.focusHistoryID : 0
  }

  // apps: [{ key, id, entry, name, pinned, windows (most recent first), active, urgent }]
  //
  // Rebuilt imperatively (coalesced) on the events that matter, NOT as a
  // binding: a binding over every toplevel's lastIpcObject re-ran once per
  // window on each refreshToplevels(), re-binding every dock item each time.
  // It is only reassigned when something visible actually changed.
  property var apps: []
  property string _appsSig: ""

  Timer { id: rebuildTimer; interval: 1; onTriggered: root.rebuild() }
  function scheduleRebuild() { rebuildTimer.restart() }

  Connections {
    target: Hyprland.toplevels
    function onValuesChanged() { root.scheduleRebuild() }
  }

  function rebuild() {
    const groups = {}
    const order = []
    for (const t of Hyprland.toplevels.values) {
      const cls = classOf(t)
      if (!cls) continue
      const k = keyFor(cls)
      if (!groups[k]) { groups[k] = { id: cls, windows: [] }; order.push(k) }
      groups[k].windows.push(t)
    }
    const wlActive = ToplevelManager.activeToplevel
    const make = (k, id, pinned) => {
      const g = groups[k]
      const e = entryFor(id) || (g ? entryFor(g.id) : null)
      const wins = g ? [...g.windows].sort((a, b) => recency(b) - recency(a)) : []
      return {
        key: k, id: id, entry: e, pinned: pinned,
        name: e ? e.name : id,
        windows: wins,
        active: wins.some(w => w === root.activeToplevel || (wlActive && w.wayland === wlActive)),
        urgent: wins.some(w => w.urgent)
      }
    }
    const out = []
    const used = {}
    for (const p of pinned) {
      const k = keyFor(p)
      if (used[k]) continue
      used[k] = true
      out.push(make(k, p, true))
    }
    for (const k of order) if (!used[k]) out.push(make(k, groups[k].id, false))

    const sig = out.map(a => [a.key, a.pinned, a.active, a.urgent, a.name,
                              a.windows.map(w => w.address).join(",")].join(":")).join("|")
    if (sig === _appsSig) return
    _appsSig = sig
    apps = out
  }

  readonly property var appByKey: {
    const m = {}
    for (const a of apps) m[a.key] = a
    return m
  }
  readonly property int pinnedCount: apps ? apps.filter(a => a.pinned).length : 0

  // Keep lastIpcObject (class, geometry, focus history) fresh, event-driven only.
  // (refreshToplevels() is async; rebuild once its reply has landed.)
  Timer { id: refreshSoon; interval: 60; onTriggered: { Hyprland.refreshToplevels(); afterRefresh.restart(); refreshLater.restart() } }
  Timer { id: refreshLater; interval: 450; onTriggered: { Hyprland.refreshToplevels(); afterRefresh.restart() } }
  Timer { id: afterRefresh; interval: 120; onTriggered: root.scheduleRebuild() }
  function refresh() { refreshSoon.restart() }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      switch (event.name) {
      case "openwindow": case "closewindow": case "movewindowv2": case "changefloatingmode":
      case "fullscreen": case "pin": case "minimized":
        root.refresh(); break
      case "urgent":
        root.scheduleRebuild(); break
      case "activespecial": case "activespecialv2": case "focusedmon": case "workspacev2":
      case "moveworkspacev2": case "monitoraddedv2": case "monitorremovedv2":
        Hyprland.refreshMonitors(); root.refresh(); break
      }
    }
  }

  Component.onCompleted: { Hyprland.refreshToplevels(); Hyprland.refreshMonitors(); afterRefresh.restart() }

  // ---- Actions -------------------------------------------------------------

  signal launched(string key)

  function focusWindow(t) {
    Hyprland.dispatch('hl.dsp.focus({ window = "address:0x' + t.address + '" })')
  }

  function closeWindow(t) {
    if (t.wayland) t.wayland.close()
    else Hyprland.dispatch('hl.dsp.window.close({ window = "address:0x' + t.address + '" })')
  }

  function closeAll(app) { for (const w of app.windows) closeWindow(w) }

  function launch(app) {
    const e = app.entry
    if (e) {
      if (e.runInTerminal) Quickshell.execDetached({ command: ["kitty", "-e", ...e.command], workingDirectory: e.workingDirectory || Quickshell.env("HOME") })
      else e.execute()
    } else {
      Quickshell.execDetached([app.id])
    }
    launched(app.key)
  }

  // Click: launch if not running; focus its most recent window; if it is
  // already focused, cycle to its least recently used window.
  function activate(app) {
    const w = app.windows
    if (w.length === 0) launch(app)
    else if (app.active && w.length > 1) focusWindow(w[w.length - 1])
    else focusWindow(w[0])
  }
}
