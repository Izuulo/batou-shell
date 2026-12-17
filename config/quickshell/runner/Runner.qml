import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import "Fuzzy.js" as Fuzzy
import "Calc.js" as Calc

// Keyboard-first app runner (replaces wofi). Centred on the focused monitor.
//   qs ipc call runner toggle | open | close | power | search <text>
// Prefixes: "=" calculator (plain arithmetic works too), ">" shell command,
// "@" or "w " open windows, ":" power actions. Right arrow (or the chevron /
// right click) lists a desktop entry's actions.
Scope {
  id: root

  property bool shown: false
  property string query: ""
  property var results: []
  property int current: 0
  property var actionsOf: null       // DesktopEntry whose actions are listed
  property string savedQuery: ""
  property string confirmKey: ""     // power action waiting for a second Enter
  property string notice: ""
  property bool hasWlCopy: false
  property var targetScreen: Quickshell.screens.length ? Quickshell.screens[0] : null
  property var appCache: []

  readonly property string mode: actionsOf ? "actions" : modeFor(query)
  readonly property var currentItem: results[current] ?? null

  // ---------------------------------------------------------------- IPC
  IpcHandler {
    target: "runner"
    function toggle(): void { if (root.shown) root.close(); else root.open("") }
    function open(): void { root.open("") }
    function close(): void { root.close() }
    // Power menu (SUPER + Esc). A second call while it's showing closes it.
    function power(): void {
      if (root.shown && root.mode === "power") root.close()
      else root.open(":")
    }
    // Open pre-filled, e.g. `qs ipc call runner search "=2^10"`.
    function search(text: string): void { root.open(text) }
  }

  // ---------------------------------------------------------------- state
  FileView {
    id: storeFile
    path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state"))
          + "/quickshell/runner.json"
    printErrors: false
    adapter: JsonAdapter {
      id: store
      property var apps: ({})        // desktop id -> { n: launches, t: last ms }
      property var commands: []      // recent ">" commands, newest first
    }
  }

  Process {
    running: true
    command: ["sh", "-c", "command -v wl-copy"]
    onExited: code => root.hasWlCopy = code === 0
  }

  Connections {
    target: DesktopEntries.applications
    function onValuesChanged() { root.buildCache(); if (root.shown) root.recompute() }
  }
  Component.onCompleted: buildCache()

  Timer {
    id: noticeTimer
    interval: 2500
    onTriggered: root.notice = ""
  }

  // Window list arrives asynchronously after refreshToplevels().
  Timer {
    id: windowsTimer
    interval: 80
    onTriggered: if (root.shown && root.mode === "windows") root.recompute()
  }

  // ---------------------------------------------------------------- open/close
  function open(q) {
    const mon = Hyprland.focusedMonitor
    const scr = mon ? Quickshell.screens.find(s => s.name === mon.name) : null
    if (scr) targetScreen = scr
    actionsOf = null
    confirmKey = ""
    notice = ""
    Hyprland.refreshToplevels()
    if (input.text === q) recompute(); else input.text = q
    shown = true
    openAnim.restart()
    input.forceActiveFocus()
    input.cursorPosition = input.text.length
  }

  function close() {
    shown = false
    actionsOf = null
    confirmKey = ""
  }

  // Esc: cancel a confirmation, leave the actions list, then close.
  function back() {
    if (confirmKey !== "") confirmKey = ""
    else if (actionsOf) leaveActions()
    else close()
  }

  function flash(msg) {
    notice = msg
    noticeTimer.restart()
  }

  // ---------------------------------------------------------------- data
  function modeFor(q) {
    if (q.startsWith("=")) return "calc"
    if (q.startsWith(">")) return "run"
    if (q.startsWith("@") || /^w\s/.test(q)) return "windows"
    if (q.startsWith(":")) return "power"
    return "apps"
  }

  function execName(e) {
    const cmd = Array.from(e.command || [])
    let i = 0
    while (i < cmd.length && (cmd[i] === "env" || /^[A-Za-z_]+=/.test(cmd[i]))) i++
    if (cmd[i] === "flatpak") {
      const id = cmd.slice(i).find(a => /^[a-zA-Z0-9_-]+\.[a-zA-Z0-9_.-]+$/.test(a)) || ""
      return id.split(".").pop().toLowerCase()
    }
    return (cmd[i] || "").split("/").pop().toLowerCase()
  }

  function buildCache() {
    appCache = DesktopEntries.applications.values
      .filter(e => e && !e.noDisplay && e.name)
      .map(e => ({
        entry: e,
        id: e.id,
        name: e.name.toLowerCase(),
        gen: (e.genericName || "").toLowerCase(),
        kw: Array.from(e.keywords || []).join(" ").toLowerCase(),
        exec: execName(e),
        comment: (e.comment || "").toLowerCase()
      }))
  }

  function appItem(e) {
    const sub = e.genericName && e.genericName !== e.name ? e.genericName : ""
    return {
      kind: "app", key: "app:" + e.id, title: e.name, subtitle: sub,
      icon: e.icon, hasActions: e.actions.length > 0, entry: e
    }
  }

  readonly property var powerActions: [
    { key: "power:lock", title: "Lock", glyph: Theme.glyph(0xF033E),
      kw: "lock screen hyprlock power", cmd: "pidof hyprlock || hyprlock" },
    { key: "power:suspend", title: "Suspend", glyph: Theme.glyph(0xF04B2),
      kw: "sleep power suspend", cmd: "systemctl suspend" },
    { key: "power:logout", title: "Log out", glyph: Theme.glyph(0xF0343),
      kw: "logout log out exit session sign out power",
      cmd: "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'" },
    { key: "power:reboot", title: "Reboot", glyph: Theme.glyph(0xF0709),
      kw: "restart reboot power", cmd: "systemctl reboot", confirm: true },
    // One-shot UEFI BootNext to Windows Boot Manager, BootOrder untouched.
    { key: "power:windows", title: "Reboot to Windows", glyph: Theme.glyph(0xF05B3),
      kw: "windows reboot restart dual boot power", cmd: "sudo -n /usr/local/bin/reboot-to-windows", confirm: true },
    { key: "power:uefi", title: "Reboot to UEFI", glyph: Theme.glyph(0xF061A),
      kw: "uefi bios firmware setup reboot restart power", cmd: "systemctl reboot --firmware-setup", confirm: true },
    { key: "power:shutdown", title: "Shut down", glyph: "",
      kw: "shutdown shut down poweroff power off halt", cmd: "systemctl poweroff", confirm: true }
  ]

  function powerItem(p) {
    return { kind: "power", key: p.key, title: p.title, glyph: p.glyph, cmd: p.cmd,
             confirm: p.confirm === true, trailing: "session" }
  }

  function powerScore(p, q) {
    return Fuzzy.scoreFields(q, [
      { text: p.title.toLowerCase(), weight: 1, fuzzy: true },
      { text: p.kw, weight: 0.8, fuzzy: false }
    ])
  }

  function calcItem(expr, res) {
    return {
      kind: "calc", key: "calc", title: "= " + res.text, subtitle: expr.trim(),
      glyph: Theme.glyph(0xF00EC), value: res.text,
      trailing: root.hasWlCopy ? "copy" : ""
    }
  }

  function appResults(q) {
    const now = Date.now()
    const stats = store.apps || {}
    if (q.trim() === "") {
      return appCache
        .map(c => ({ c: c, s: Fuzzy.usageBoost(stats[c.id], now) }))
        .sort((a, b) => b.s - a.s || a.c.name.localeCompare(b.c.name))
        .map(x => appItem(x.c.entry))
    }
    const scored = []
    for (const c of appCache) {
      const s = Fuzzy.scoreFields(q, [
        { text: c.name, weight: 1, fuzzy: true },
        { text: c.gen, weight: 0.75, fuzzy: true },
        { text: c.kw, weight: 0.6, fuzzy: false },
        { text: c.exec, weight: 0.6, fuzzy: true },
        { text: c.comment, weight: 0.3, fuzzy: false }
      ])
      if (s > 0) scored.push({ item: appItem(c.entry), s: s + Fuzzy.usageBoost(stats[c.id], now), n: c.name })
    }
    if (q.trim().length >= 3) {
      for (const p of powerActions) {
        const s = powerScore(p, q) * 0.85
        if (s > 0) scored.push({ item: powerItem(p), s: s, n: p.title })
      }
    }
    scored.sort((a, b) => b.s - a.s || a.n.localeCompare(b.n))
    const out = scored.slice(0, 50).map(x => x.item)
    if (Calc.looksLikeMath(q)) out.unshift(calcItem(q, Calc.calc(q)))
    return out
  }

  function actionResults(q) {
    const e = actionsOf
    const items = [{ kind: "app", key: "app:" + e.id, title: "Open " + e.name, icon: e.icon, entry: e }]
      .concat(Array.from(e.actions).map(a => ({
        kind: "action", key: "act:" + e.id + ":" + a.id, title: a.name, subtitle: "",
        icon: a.icon || e.icon, entry: e, action: a
      })))
    if (q.trim() === "") return items
    return items
      .map(it => ({ it: it, s: Fuzzy.scoreFields(q, [{ text: it.title.toLowerCase(), weight: 1, fuzzy: true }]) }))
      .filter(x => x.s > 0)
      .sort((a, b) => b.s - a.s)
      .map(x => x.it)
  }

  function calcResults(expr) {
    if (expr.trim() === "")
      return [{ kind: "info", key: "calc", title: "Type an expression", subtitle: "2^10, sqrt(2)*pi, 15% 80 …",
                glyph: Theme.glyph(0xF00EC) }]
    const res = Calc.calc(expr)
    if (!res.ok)
      return [{ kind: "info", key: "calc", title: "…", subtitle: res.error, glyph: Theme.glyph(0xF00EC) }]
    return [calcItem(expr, res)]
  }

  function runResults(cmd) {
    const out = []
    if (cmd !== "")
      out.push({ kind: "run", key: "run", title: cmd, subtitle: "", glyph: "", cmd: cmd, trailing: "sh" })
    else
      out.push({ kind: "info", key: "run", title: "Type a shell command", subtitle: "", glyph: "" })
    const hist = Array.from(store.commands || [])
    const q = cmd.toLowerCase()
    for (const h of hist) {
      if (h === cmd) continue
      if (q && Fuzzy.scoreOne(q, h.toLowerCase(), true) <= 0) continue
      out.push({ kind: "run", key: "run:" + h, title: h, subtitle: "", glyph: Theme.glyph(0xF02DA),
                 cmd: h, trailing: "history" })
    }
    return out
  }

  function windowResults(q) {
    const items = Hyprland.toplevels.values.map(t => {
      const ipc = t.lastIpcObject || {}
      const appId = (t.wayland && t.wayland.appId) || ipc["class"] || ""
      const de = appId ? DesktopEntries.heuristicLookup(appId) : null
      const ws = t.workspace ? t.workspace.name : ""
      return {
        kind: "window", key: "win:" + t.address,
        title: t.title || appId, subtitle: de ? de.name : appId,
        icon: de ? de.icon : appId, glyph: Theme.glyph(0xF05AF),
        trailing: ws ? (ws.startsWith("special:") ? ws.slice(8) : "ws " + ws) : "",
        address: t.address,
        order: ipc.focusHistoryID ?? 999,
        hay: [(t.title || "").toLowerCase(), appId.toLowerCase(), (de ? de.name : "").toLowerCase()]
      }
    }).filter(w => w.address)
    if (q.trim() === "") return items.sort((a, b) => a.order - b.order)
    return items
      .map(w => ({ w: w, s: Fuzzy.scoreFields(q, [
        { text: w.hay[2], weight: 1, fuzzy: true },
        { text: w.hay[0], weight: 0.9, fuzzy: true },
        { text: w.hay[1], weight: 0.8, fuzzy: true }
      ]) }))
      .filter(x => x.s > 0)
      .sort((a, b) => b.s - a.s || a.w.order - b.w.order)
      .map(x => x.w)
  }

  function powerResults(q) {
    if (q.trim() === "") return powerActions.map(powerItem)
    return powerActions
      .map(p => ({ p: p, s: powerScore(p, q) }))
      .filter(x => x.s > 0)
      .sort((a, b) => b.s - a.s)
      .map(x => powerItem(x.p))
  }

  function recompute() {
    confirmKey = ""
    const q = query
    const m = actionsOf ? "actions" : modeFor(q)
    let r
    if (m === "actions") r = actionResults(q)
    else if (m === "calc") r = calcResults(q.slice(1))
    else if (m === "run") r = runResults(q.slice(1).trim())
    else if (m === "windows") r = windowResults(q.startsWith("@") ? q.slice(1) : q.slice(2))
    else if (m === "power") r = powerResults(q.slice(1))
    else r = appResults(q)
    results = r
    current = 0
    list.positionViewAtBeginning()
  }

  onQueryChanged: {
    if (modeFor(query) === "windows") { Hyprland.refreshToplevels(); windowsTimer.restart() }
    recompute()
  }
  onCurrentChanged: {
    confirmKey = ""
    if (current >= 0 && current < list.count) list.positionViewAtIndex(current, ListView.Contain)
  }

  function move(d) {
    const n = results.length
    if (n === 0) return
    current = ((current + d) % n + n) % n
  }

  function page(d) {
    const n = results.length
    if (n === 0) return
    current = Math.max(0, Math.min(n - 1, current + d))
  }

  // ---------------------------------------------------------------- actions
  function recordUse(id) {
    const apps = Object.assign({}, store.apps || {})
    const s = apps[id] || { n: 0, t: 0 }
    apps[id] = { n: (s.n || 0) + 1, t: Date.now() }
    store.apps = apps
    storeFile.writeAdapter()
  }

  function recordCommand(cmd) {
    const list = [cmd].concat(Array.from(store.commands || []).filter(c => c !== cmd)).slice(0, 25)
    store.commands = list
    storeFile.writeAdapter()
  }

  function launchEntry(e, action) {
    const cmd = Array.from((action || e).command || [])
    if (cmd.length === 0) return
    const full = e.runInTerminal ? ["kitty", "-e"].concat(cmd) : cmd
    Quickshell.execDetached({
      command: full,
      workingDirectory: e.workingDirectory || Quickshell.env("HOME")
    })
    recordUse(e.id)
  }

  function enterActions() {
    const it = currentItem
    if (!it || !it.hasActions) return
    savedQuery = query
    actionsOf = it.entry
    if (input.text === "") recompute(); else input.text = ""
  }

  function leaveActions() {
    const id = actionsOf ? actionsOf.id : ""
    actionsOf = null
    if (input.text === savedQuery) recompute(); else input.text = savedQuery
    input.cursorPosition = input.text.length
    const i = results.findIndex(r => r.key === "app:" + id)
    if (i >= 0) current = i
  }

  function activate(i, shift) {
    const it = results[i]
    if (!it) return
    current = i
    switch (it.kind) {
    case "app":
      close()
      launchEntry(it.entry, null)
      break
    case "action":
      close()
      launchEntry(it.entry, it.action)
      break
    case "calc":
      if (root.hasWlCopy) {
        Quickshell.execDetached(["wl-copy", "--", it.value])
        close()
      } else {
        input.text = "=" + it.value
        input.cursorPosition = input.text.length
        flash("result: " + it.value)
      }
      break
    case "run":
      close()
      recordCommand(it.cmd)
      Quickshell.execDetached({
        command: shift ? ["kitty", "--hold", "sh", "-c", it.cmd] : ["sh", "-c", it.cmd],
        workingDirectory: Quickshell.env("HOME")
      })
      break
    case "window":
      close()
      Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${it.address}" })`)
      break
    case "power":
      if (it.confirm && confirmKey !== it.key) {
        confirmKey = it.key
        return
      }
      close()
      Quickshell.execDetached(["sh", "-c", it.cmd])
      break
    }
  }

  function hintFor(it) {
    const k = it ? it.kind : ""
    if (mode === "actions") return "↵ run   ← back   esc back"
    if (k === "calc") return root.hasWlCopy ? "↵ copy result" : "↵ keep result"
    if (k === "run") return "↵ run   ⇧↵ run in kitty"
    if (k === "window") return "↵ focus window"
    if (k === "power") return confirmKey !== "" ? "↵ confirm   esc cancel" : "↵ run   reboot / shut down ask first"
    if (mode === "calc") return "calculator"
    if (mode === "run") return "↵ run   ⇧↵ run in kitty"
    if (mode === "windows") return "no windows"
    return "↵ open" + (it && it.hasActions ? "   → actions" : "") + "   = calc   > run   @ windows   : power"
  }

  readonly property var modeInfo: ({
    apps:    { glyph: "",              label: "" },
    calc:    { glyph: Theme.glyph(0xF00EC),  label: "calc" },
    run:     { glyph: "",              label: "run" },
    windows: { glyph: Theme.glyph(0xF05AF),  label: "windows" },
    power:   { glyph: "",              label: "power" },
    actions: { glyph: Theme.glyph(0xF0142),  label: "actions" }
  })

  // ---------------------------------------------------------------- window
  PanelWindow {
    id: win
    visible: root.shown
    screen: root.targetScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "quickshell-runner"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    // Outside click closes.
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      onClicked: root.close()
    }

    readonly property int maxCardHeight: 2 * (RunnerStyle.padding + Theme.border)
      + 30 + 8 + RunnerStyle.maxRows * RunnerStyle.rowHeight + 6 + 16

    Rectangle {
      id: card
      width: RunnerStyle.width
      height: body.implicitHeight + 2 * (RunnerStyle.padding + Theme.border)
      x: Math.round((parent.width - width) / 2)
      // Top edge fixed where a full card would be centred: shrinking lists
      // don't make the search field jump.
      y: Math.round((parent.height - win.maxCardHeight) / 2)
      color: Theme.popupBg
      radius: Theme.radius
      border.width: Theme.border
      border.color: Theme.borderColor
      transformOrigin: Item.Top

      ParallelAnimation {
        id: openAnim
        NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: RunnerStyle.openMs; easing.type: Easing.OutCubic }
        NumberAnimation { target: card; property: "scale"; from: 0.97; to: 1; duration: RunnerStyle.openMs; easing.type: Easing.OutCubic }
      }

      // Swallow clicks so they don't reach the close area.
      MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

      Column {
        id: body
        x: RunnerStyle.padding + Theme.border
        y: RunnerStyle.padding + Theme.border
        width: parent.width - 2 * x
        spacing: 0

        // Search field
        Rectangle {
          width: parent.width
          height: 30
          color: RunnerStyle.inputBg
          radius: RunnerStyle.inputRadius
          border.width: 1
          border.color: input.activeFocus ? RunnerStyle.inputBorderFocus : RunnerStyle.inputBorder

          Text {
            id: modeGlyph
            x: 9
            width: 14
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: root.modeInfo[root.mode].glyph
            color: root.mode === "apps" ? Theme.faint : Theme.accent
            font.family: Theme.font
            font.pixelSize: 13
          }

          TextInput {
            id: input
            anchors.left: modeGlyph.right
            anchors.leftMargin: 8
            anchors.right: badge.visible ? badge.left : parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.text
            selectionColor: RunnerStyle.selected
            selectedTextColor: RunnerStyle.textSelected
            font.family: Theme.font
            font.pixelSize: RunnerStyle.fontSize
            clip: true
            focus: true
            onTextChanged: root.query = text

            Text {
              anchors.fill: parent
              verticalAlignment: Text.AlignVCenter
              visible: input.text === ""
              text: root.actionsOf ? root.actionsOf.name + " actions"
                  : "Search apps, = calc, > run, @ windows, : power"
              color: Theme.faint
              font: input.font
              elide: Text.ElideRight
            }

            Keys.onPressed: e => {
              const ctrl = e.modifiers & Qt.ControlModifier
              const shift = e.modifiers & Qt.ShiftModifier
              const k = e.key
              if (k === Qt.Key_Escape) root.back()
              else if (k === Qt.Key_Return || k === Qt.Key_Enter) root.activate(root.current, shift)
              else if (k === Qt.Key_Down || k === Qt.Key_Tab) root.move(1)
              else if (k === Qt.Key_Up || k === Qt.Key_Backtab) root.move(-1)
              else if (ctrl && (k === Qt.Key_J || k === Qt.Key_N)) root.move(1)
              else if (ctrl && (k === Qt.Key_K || k === Qt.Key_P)) root.move(-1)
              else if (k === Qt.Key_PageDown) root.page(RunnerStyle.maxRows - 1)
              else if (k === Qt.Key_PageUp) root.page(-(RunnerStyle.maxRows - 1))
              else if (k === Qt.Key_Right && input.cursorPosition === input.text.length
                       && root.currentItem && root.currentItem.hasActions) root.enterActions()
              else if (k === Qt.Key_Left && root.actionsOf && input.cursorPosition === 0) root.leaveActions()
              else if (k === Qt.Key_Backspace && root.actionsOf && input.text === "") root.leaveActions()
              else return
              e.accepted = true
            }
          }

          Text {
            id: badge
            anchors.right: parent.right
            anchors.rightMargin: 9
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: root.modeInfo[root.mode].label
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: RunnerStyle.smallSize
          }
        }

        Item { width: 1; height: 8 }

        // Actions breadcrumb
        Item {
          width: parent.width
          height: visible ? 22 : 0
          visible: root.actionsOf !== null
          Text {
            x: RunnerStyle.rowPadding
            anchors.verticalCenter: parent.verticalCenter
            text: Theme.glyph(0xF0141) + "  " + (root.actionsOf ? root.actionsOf.name : "")
            color: RunnerStyle.dim
            font.family: Theme.font
            font.pixelSize: RunnerStyle.smallSize
          }
          MouseArea { anchors.fill: parent; onClicked: root.leaveActions() }
        }

        ListView {
          id: list
          width: parent.width
          height: Math.max(1, Math.min(count, RunnerStyle.maxRows)) * RunnerStyle.rowHeight
          model: root.results
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          interactive: count > RunnerStyle.maxRows
          reuseItems: true

          delegate: RunnerRow {
            selected: index === root.current
            confirming: root.confirmKey !== "" && modelData.key === root.confirmKey
            onActivated: i => root.activate(i, false)
            onActionsRequested: i => { root.current = i; root.enterActions() }
          }

          Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: root.mode === "windows" ? "No matching windows" : "No matches"
            color: RunnerStyle.dim
            font.family: Theme.font
            font.pixelSize: RunnerStyle.fontSize
          }
        }

        Item { width: 1; height: 6 }

        // Hint line
        Item {
          width: parent.width
          height: 16
          Text {
            x: RunnerStyle.rowPadding
            width: parent.width - 2 * x
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: root.notice !== "" ? root.notice : root.hintFor(root.currentItem)
            color: root.notice !== "" ? Theme.accent : Theme.faint
            font.family: Theme.font
            font.pixelSize: RunnerStyle.smallSize
          }
        }
      }
    }
  }
}
