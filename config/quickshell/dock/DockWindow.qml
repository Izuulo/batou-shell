import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.appmenu

// The dock on one screen: a layer surface at the bottom centre, only as big
// as the dock plus tooltip headroom. Slots never move or resize on hover;
// only the hovered icon scales up a little in place (DockItem). The surface
// only resizes when apps are added/removed. Only the dock itself (or,
// when hidden, a 2px strip at the screen edge) takes input, via `mask`.
PanelWindow {
  id: win
  required property var modelData
  property bool dockEnabled: true
  property bool autohide: true
  property int revealSerial: 0

  // ---- Geometry (hypr-dock: icon 40, button padding 4) --------------------
  readonly property int iconSize: 40
  readonly property int slotW: 48
  readonly property int slotH: 50           // icon + room for the indicator dots
  readonly property int iconBottom: 8       // icon bottom above the slot bottom
  readonly property int padX: 6
  readonly property int padTop: 4
  readonly property int padBottom: 2
  readonly property int sepW: 13
  readonly property int bgH: padTop + slotH + padBottom
  readonly property real hoverScale: 1.12   // only the hovered icon, in place
  readonly property int extraTop: Math.ceil(iconSize * (hoverScale - 1)) + 2
  readonly property int tipMaxW: 220
  readonly property int tipRoom: 38         // tooltip height + gaps
  readonly property int sideRoom: tipMaxW / 2
  readonly property string sepKey: "\u0001sep"         // pinned | running-only
  readonly property string launcherSepKey: "\u0001sep0" // app menu | pinned
  readonly property string launcherKey: "\u0001apps"    // the app menu launcher, always first
  readonly property int pinnedOffset: 2                 // launcher + its separator
  function isSep(k) { return k === sepKey || k === launcherSepKey }

  readonly property var hmon: Hyprland.monitorFor(modelData)

  screen: modelData
  anchors.bottom: true
  implicitWidth: Math.ceil(baseDockW + 2 * sideRoom)
  implicitHeight: Theme.gap + bgH + extraTop + tipRoom
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "quickshell-dock"
  WlrLayershell.layer: WlrLayer.Top
  mask: Region { item: hitbox }

  // ---- Model -------------------------------------------------------------
  readonly property var keys: {
    const a = DockService.apps
    const out = [launcherKey, launcherSepKey]
    let sepDone = false
    for (let i = 0; i < a.length; i++) {
      if (!a[i].pinned && !sepDone) { if (i > 0) out.push(sepKey); sepDone = true }
      out.push(a[i].key)
    }
    return out
  }
  readonly property int pinnedCount: DockService.pinnedCount

  // Order while dragging: the dragged key moved to its drop slot.
  readonly property var displayKeys: {
    if (!dragging) return keys
    const ks = keys.filter(k => k !== dragKey)
    ks.splice(dragTarget, 0, dragKey)
    return ks
  }

  function baseW(k) { return isSep(k) ? sepW : slotW }
  readonly property real baseInnerW: keys.reduce((s, k) => s + baseW(k), 0)
  readonly property real baseDockW: baseInnerW + 2 * padX
  readonly property real baseInnerLeft: Math.round((width - baseDockW) / 2) + padX

  // ---- Pointer -------------------------------------------------------------
  // Testing aid (no effect normally): QS_DOCK_TEST_HOVER=<x> fakes the pointer
  // at window x on the screen at x=0 (QS_DOCK_TEST_SWEEP=1 sweeps it across);
  // QS_DOCK_TEST_MENU=<key> opens a menu.
  readonly property bool testMode: !!Quickshell.env("QS_DOCK_TEST_HOVER") && modelData.x === 0
  readonly property bool testSweep: testMode && !!Quickshell.env("QS_DOCK_TEST_SWEEP")
  readonly property int sweepMs: Math.max(1500, Number(Quickshell.env("QS_DOCK_TEST_SWEEP")) || 0)
  property real sweepX: 0
  SequentialAnimation on sweepX {
    running: win.testSweep && win.ready; loops: Animation.Infinite
    NumberAnimation { from: win.baseInnerLeft - 20; to: win.baseInnerLeft + win.baseInnerW + 20; duration: win.sweepMs }
    NumberAnimation { to: win.baseInnerLeft - 20; duration: win.sweepMs }
  }
  readonly property real pointerX: testMode ? (testSweep ? sweepX : Number(Quickshell.env("QS_DOCK_TEST_HOVER"))) : mouse.mouseX
  readonly property bool hovered: mouse.containsMouse || testMode

  // Fixed slot positions: depends only on the icon order, never on the pointer.
  readonly property var layout: {
    const x = {}, w = {}
    let cx = baseInnerLeft
    for (const k of displayKeys) { const bw = baseW(k); x[k] = cx; w[k] = bw; cx += bw }
    return { x: x, w: w, left: baseInnerLeft - padX, width: baseDockW }
  }

  function keyAt(px) {
    const L = layout
    for (const k of displayKeys) if (px >= L.x[k] && px < L.x[k] + L.w[k]) return k
    return ""
  }
  readonly property string pressedKey: mouse.pressed && !dragging ? mouse.pressKey : ""
  readonly property string hoveredKey: hovered && !dragging && !menu.visible
      && pointerX >= layout.left && pointerX < layout.left + layout.width ? keyAt(pointerX) : ""

  // ---- Drag to reorder pinned apps -------------------------------------------
  property bool dragging: false
  property string dragKey: ""
  property int dragTarget: 0
  property real grabOffset: 0
  property bool settling: false
  readonly property bool animateLayout: dragging || settling
  Timer { id: settle; interval: 320; onTriggered: win.settling = false }
  function startSettle() { settling = true; settle.restart() }
  // Animate positions only when the set/order of icons really changes (the
  // keys array is rebuilt often; compare its contents, not its identity).
  readonly property string keysSig: keys.join("|")
  onKeysSigChanged: if (ready) startSettle()
  property bool ready: false
  Timer { interval: 2500; running: win.testMode && !!Quickshell.env("QS_DOCK_TEST_MENU"); onTriggered: menu.openFor(Quickshell.env("QS_DOCK_TEST_MENU")) }
  Timer { interval: 1500; running: true; onTriggered: win.ready = true }

  // ---- Autohide (SmartView) --------------------------------------------------
  // Shown when hovered, when its menu is open, or when no window on this
  // monitor's active (or open special) workspace overlaps the dock's area.
  readonly property bool overlapped: {
    const mon = hmon
    if (!mon) return false
    const ws = mon.activeWorkspace
    const special = mon.lastIpcObject && mon.lastIpcObject.specialWorkspace
        ? mon.lastIpcObject.specialWorkspace.name : ""
    let wins = []
    if (ws) {
      if (ws.hasFullscreen) return true
      wins = ws.toplevels.values
    }
    if (special) wins = wins.concat(Hyprland.toplevels.values.filter(t => t.workspace && t.workspace.name === special))
    const x0 = mon.x + (modelData.width - baseDockW) / 2, x1 = x0 + baseDockW
    const y1 = mon.y + modelData.height, y0 = y1 - Theme.gap - bgH
    for (const t of wins) {
      const o = t.lastIpcObject
      if (!o || !o.at || !o.size) return true
      if (o.hidden) continue
      if (o.at[0] < x1 && o.at[0] + o.size[0] > x0 && o.at[1] < y1 && o.at[1] + o.size[1] > y0) return true
    }
    return false
  }

  Timer { id: hold; interval: 400 }                  // hypr-dock AutoHideDelay
  Timer { id: revealTimer; interval: 2500 }
  onRevealSerialChanged: if (revealSerial > 0) revealTimer.restart()
  onHoveredChanged: if (!hovered) { hold.restart(); DockService.refresh() }

  readonly property bool shown: dockEnabled && (!autohide || hovered || hold.running || revealTimer.running
      || menu.visible || dragging || !overlapped || appMenuHere || preview.want)
  // Opened from this dock: stay up until the menu closes (Windows 11 style).
  readonly property bool appMenuHere: AppMenuState.isOpen && AppMenuState.placement === "dock"
                                     && AppMenuState.screen === win.screen

  // Input region: the dock (plus the magnification zone while hovered), or a
  // 2px strip at the screen edge while hidden.
  Item {
    id: hitbox
    readonly property bool open: win.shown
    x: !win.dockEnabled ? 0 : win.baseInnerLeft - win.padX
    width: !win.dockEnabled ? 0 : win.baseDockW
    y: !win.dockEnabled ? 0 : open ? win.height - Theme.gap - win.bgH - win.extraTop : win.height - 2
    height: !win.dockEnabled ? 0 : win.height - y
  }

  // ---- Visuals --------------------------------------------------------------
  Item {
    id: content
    width: win.width
    height: win.height
    y: win.shown ? 0 : win.bgH + Theme.gap + 6
    opacity: win.shown ? 1 : 0
    Behavior on y { NumberAnimation { duration: 280; easing.type: win.shown ? Easing.OutCubic : Easing.InCubic } }
    Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.InOutQuad } }

    readonly property real bgTop: win.height - Theme.gap - win.bgH

    Rectangle {
      id: bg
      x: win.layout.left
      width: win.layout.width
      y: content.bgTop
      height: win.bgH
      radius: Theme.radius
      color: Theme.bg
      Behavior on x { enabled: win.animateLayout; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
      Behavior on width { enabled: win.animateLayout; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }

    Repeater {
      model: ScriptModel { values: win.keys }
      delegate: DockItem {
        required property string modelData
        dock: win
        key: modelData
        y: content.bgTop + win.padTop
      }
    }

    // Tooltip: the app name above the hovered icon.
    Rectangle {
      id: tip
      readonly property string key: win.isSep(win.hoveredKey) ? "" : win.hoveredKey
      readonly property var app: key === win.launcherKey ? { name: "Apps" } : key ? DockService.appByKey[key] : null
      property string label: ""
      onAppChanged: if (app) label = app.name
      visible: opacity > 0
      opacity: app && !win.dragging && !preview.want ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: 120 } }
      width: Math.min(win.tipMaxW, tipText.implicitWidth + 20)
      height: tipText.implicitHeight + 10
      radius: Theme.radius
      color: Theme.popupBg
      border.width: Theme.border
      border.color: Theme.borderColor
      x: key ? Math.max(0, Math.min(win.width - width, Math.round(win.layout.x[key] + win.layout.w[key] / 2 - width / 2))) : x
      y: key ? Math.round(content.bgTop + win.padTop + win.slotH - win.iconBottom - win.iconSize * win.hoverScale - 10 - height) : y
      Behavior on x { enabled: tip.opacity > 0.5; NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

      Text {
        id: tipText
        anchors.centerIn: parent
        width: Math.min(implicitWidth, win.tipMaxW - 20)
        elide: Text.ElideRight
        text: tip.label
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
      }
    }
  }

  DockMenu { id: menu; dock: win }

  // ---- Window previews (Windows 11 style) -------------------------------------
  // Hover an app with windows for 300 ms (or click one with several) to show
  // its window thumbnails. While a preview is open, hovering another app swaps
  // to it at once. Leaving both the icons and the preview closes it after a
  // short grace period, which also bridges the gap between them.
  DockPreview { id: preview; dock: win }

  readonly property string previewCandidate: {
    const k = hoveredKey
    if (!k || isSep(k) || k === launcherKey) return ""
    const a = DockService.appByKey[k]
    return a && a.windows.length > 0 ? k : ""
  }
  onPreviewCandidateChanged: {
    if (!previewCandidate) previewDelay.stop()
    else if (preview.want) preview.show(previewCandidate, preview.sticky && preview.key === previewCandidate)
    else previewDelay.restart()
  }
  Timer {
    id: previewDelay
    interval: 300
    onTriggered: if (win.previewCandidate && !menu.visible) preview.show(win.previewCandidate, false)
  }
  readonly property bool previewKeep: previewCandidate !== "" || preview.hovered
  onPreviewKeepChanged: if (previewKeep) previewGrace.stop(); else if (preview.want) previewGrace.restart()
  Timer { id: previewGrace; interval: 250; onTriggered: if (!win.previewKeep) preview.hide() }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    property string pressKey: ""
    property real pressX: 0
    property bool moved: false

    onPressed: m => {
      pressKey = win.keyAt(m.x)
      pressX = m.x
      moved = false
    }
    onPositionChanged: m => {
      if (!pressed || !(pressedButtons & Qt.LeftButton)) return
      const app = DockService.appByKey[pressKey]
      if (!win.dragging && app && app.pinned && Math.abs(m.x - pressX) > 8) {
        win.dragKey = pressKey
        win.grabOffset = pressX - win.layout.x[pressKey]
        win.dragTarget = win.displayKeys.indexOf(pressKey)
        win.dragging = true
        moved = true
      }
      if (win.dragging) {
        const pos = m.x - win.grabOffset - win.baseInnerLeft
        const slot = Math.round((pos - win.slotW - win.sepW) / win.slotW)
        win.dragTarget = win.pinnedOffset + Math.max(0, Math.min(win.pinnedCount - 1, slot))
      }
    }
    onReleased: m => {
      if (!win.dragging) return
      const from = DockService.apps.findIndex(a => a.key === win.dragKey)
      const to = win.dragTarget - win.pinnedOffset
      win.startSettle()
      win.dragging = false
      if (from >= 0 && from !== to) DockService.movePinned(from, to)
    }
    onClicked: m => {
      if (moved) return
      const key = win.keyAt(m.x)
      if (key === win.launcherKey) {
        if (m.button === Qt.LeftButton) AppMenuState.toggle(win.screen, "dock")
        return
      }
      const app = DockService.appByKey[key]
      if (!app) return
      if (m.button === Qt.LeftButton) {
        previewDelay.stop()
        if (app.windows.length > 1) preview.show(key, true)     // pick a window
        else { preview.hide(); DockService.activate(app) }       // launch / focus
      } else if (m.button === Qt.MiddleButton) {
        preview.hide(); DockService.launch(app)
      } else if (m.button === Qt.RightButton) {
        preview.hide(); previewDelay.stop(); menu.openFor(key)
      }
    }
  }
}
