import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs

// The app menu itself: a layer-shell panel under the bar's logo. It takes
// exclusive keyboard focus while open (so the IPC/keybind path works without
// a click) and a Hyprland focus grab closes it on an outside click.
PanelWindow {
  id: win
  required property AppData store

  // Local geometry/colours on top of Theme.
  readonly property int panelWidth: 760
  readonly property int panelHeight: 580
  readonly property int sidebarWidth: 176
  readonly property color dimText: "#8a8575"
  readonly property color fieldBg: "#0fd8d4cc"

  // ---- open/close + animation ------------------------------------------
  readonly property bool wanted: AppMenuState.isOpen
  property real progress: wanted ? 1 : 0
  Behavior on progress { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

  screen: AppMenuState.screen
  visible: wanted || progress > 0
  color: "transparent"
  // Placement (AppMenuState.placement):
  //   bar    under the logo, top left, lined up with the tiled windows
  //   center floating in the lower centre, 8 % of the screen height up (SUPER)
  //   dock   centred just above the dock (resting top 62px + gaps_out)
  readonly property string placement: AppMenuState.placement
  readonly property bool atBar: placement === "bar"
  readonly property int barTop: Theme.gap + Theme.barHeight + Theme.gap
  readonly property int bottomGap: placement === "dock" ? 62 + Theme.gap
                                 : Math.round((screen?.height ?? 1080) * 0.08)
  anchors { top: atBar; left: atBar; bottom: !atBar }
  margins { top: atBar ? barTop : 0; left: atBar ? Theme.gap : 0; bottom: atBar ? 0 : bottomGap }
  exclusionMode: ExclusionMode.Ignore
  implicitWidth: panelWidth
  implicitHeight: Math.min(panelHeight, (screen?.height ?? 1080) - barTop
                           - (atBar ? Theme.gap : bottomGap + Theme.gap))

  WlrLayershell.namespace: "quickshell-appmenu"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  HyprlandFocusGrab {
    id: grab
    windows: [win]
    active: win.wanted && win.visible
    onCleared: AppMenuState.close()
  }

  onWantedChanged: if (wanted) reset()

  function reset() {
    ctx.close()
    pending = null
    search.text = ""
    view = "favorites"   // always start on Favorites
    toTop()
    pinned.reset()
    session.refresh()
    Qt.callLater(() => search.forceActiveFocus())
  }

  // ---- view state ----------------------------------------------------------
  property string view: "favorites"
  readonly property string query: search.text
  readonly property bool searching: query.trim() !== ""
  readonly property var results: searching ? store.search(query, view === "hidden") : store.entriesFor(view)
  readonly property var viewInfo: store.views.find(v => v.key === view) ?? store.views[2]
  // Favorites (not searching) shows the Win11-style pinned grid instead of the list.
  readonly property bool gridMode: view === "favorites" && !searching && store.favoriteEntries.length > 0
  readonly property var recentPreview: store.recentEntries.slice(0, 6)

  function relativeTime(t) {
    if (!t) return ""
    const m = Math.floor((Date.now() - t) / 60000)
    if (m < 1) return "Just now"
    if (m < 60) return `${m} min ago`
    const h = Math.floor(m / 60)
    if (h < 24) return `${h} h ago`
    const d = Math.floor(h / 24)
    return d === 1 ? "Yesterday" : `${d} days ago`
  }

  // After the model has caught up, start from the top again.
  function toTop() {
    Qt.callLater(() => { list.currentIndex = 0; list.positionViewAtBeginning() })
  }
  onQueryChanged: toTop()

  function setView(key) {
    if (key === view) return
    view = key
    search.text = ""
    toTop()
  }
  function cycleView(d) {
    const v = store.views
    const i = v.findIndex(x => x.key === view)
    setView(v[(i + d + v.length) % v.length].key)
  }

  function moveSelection(d) {
    if (list.count === 0) return
    list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + d))
    list.positionViewAtIndex(list.currentIndex, ListView.Contain)
  }

  function launch(entry, action) {
    if (!entry) return
    store.launch(entry, action)
    AppMenuState.close()
  }

  function openContextFor(index, x, y, fromKeyboard) {
    const e = results[index]
    if (!e) return
    list.currentIndex = index
    ctx.openFor(e, view, searching, x, y, fromKeyboard)
  }

  function openContextForEntry(e, view_, x, y, fromKeyboard) {
    if (e) ctx.openFor(e, view_, false, x, y, fromKeyboard)
  }

  function openContextForCurrent() {
    if (gridMode) {
      const i = pinned.currentIndex
      const p = pinned.mapToItem(ctx, pinned.slotX(i) + 24, pinned.slotY(i) - pinned.contentY + pinned.tileHeight - 8)
      openContextForEntry(pinned.currentEntry, "favorites", p.x, p.y, true)
      return
    }
    const item = list.currentItem
    if (!item) return
    const p = item.mapToItem(ctx, 48, item.height - 4)
    openContextFor(list.currentIndex, p.x, p.y, true)
  }

  // ---- session / power ---------------------------------------------------
  // { label, verb, glyph, cmd } waiting for confirmation, or null.
  property var pending: null
  property string hint: ""

  function power(a) {
    if (a.confirm) { pending = a; return }
    runPower(a)
  }
  function runPower(a) {
    pending = null
    AppMenuState.close()
    Quickshell.execDetached(["sh", "-c", a.cmd])
  }

  readonly property var powerActions: [
    { key: "lock", label: "Lock", glyph: 0xF033E, cmd: session.lockCmd, confirm: false },
    { key: "suspend", label: "Suspend", glyph: 0xF04B2, cmd: "systemctl suspend", confirm: false },
    { key: "logout", label: "Log out", verb: "Log out", glyph: 0xF0343, confirm: true,
      cmd: "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'" },
    { key: "reboot", label: "Reboot", verb: "Reboot", glyph: 0xF0709, cmd: "systemctl reboot", confirm: true },
    { key: "windows", label: "Reboot to Windows", verb: "Reboot to Windows", glyph: 0xF05B3,
      cmd: "sudo -n /usr/local/bin/reboot-to-windows", confirm: true },
    { key: "uefi", label: "Reboot to UEFI", verb: "Reboot to UEFI", glyph: 0xF061A,
      cmd: "systemctl reboot --firmware-setup", confirm: true },
    { key: "poweroff", label: "Shut down", verb: "Shut down", glyph: 0xF0425, cmd: "systemctl poweroff", confirm: true }
  ].filter(a => a.key !== "lock" || session.lockCmd !== "")

  // Settings tools, shown when installed.
  readonly property var settingsCatalog: [
    { cmd: "nm-connection-editor", label: "Network connections", glyph: 0xF0317 },
    { cmd: "pavucontrol", label: "Sound", glyph: 0xF057E },
    { cmd: "blueman-manager", label: "Bluetooth", glyph: 0xF00AF },
    { cmd: "nwg-look", label: "Appearance", glyph: 0xF03D8 },
    { cmd: "qt6ct", label: "Qt settings", glyph: 0xF0493 }
  ]

  QtObject {
    id: session
    property string user: Quickshell.env("USER") ?? ""
    property string fullName: ""
    property string host: ""
    property string uptime: ""
    property string lockCmd: ""
    property string avatar: ""
    property var tools: []

    function refresh() { if (!info.running) info.running = true }
  }

  Process {
    id: info
    running: true
    command: ["sh", "-c", `
echo "$(getent passwd "$USER" | cut -d: -f5 | cut -d, -f1)"
cat /proc/sys/kernel/hostname
cut -d' ' -f1 /proc/uptime
for c in hyprlock swaylock; do command -v $c >/dev/null 2>&1 && { echo $c; break; }; done; echo
for c in ${win.settingsCatalog.map(s => s.cmd).join(" ")}; do command -v $c >/dev/null 2>&1 && printf '%s ' $c; done; echo
for f in "$HOME/.face" "$HOME/.face.icon" "/var/lib/AccountsService/icons/$USER"; do [ -r "$f" ] && { echo "$f"; break; }; done; echo`]
    stdout: StdioCollector {
      onStreamFinished: {
        const l = text.split("\n")
        session.fullName = (l[0] ?? "").trim()
        session.host = (l[1] ?? "").trim()
        const s = Math.floor(parseFloat(l[2] ?? "0"))
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
        session.uptime = (d > 0 ? d + "d " : "") + (d > 0 || h > 0 ? h + "h " : "") + m + "m"
        session.lockCmd = (l[3] ?? "").trim()
        const have = (l[4] ?? "").trim().split(" ")
        session.tools = win.settingsCatalog.filter(t => have.indexOf(t.cmd) >= 0)
        session.avatar = (l[5] ?? "").trim()
      }
    }
  }

  // ---- keyboard ---------------------------------------------------------------
  function handleKey(event) {
    const k = event.key
    const ctrl = event.modifiers & Qt.ControlModifier
    const shift = event.modifiers & Qt.ShiftModifier

    if (pinned.dragging) {
      if (k === Qt.Key_Escape) pinned.cancelDrag()
      event.accepted = true
      return
    }
    if (ctx.visible) {
      if (k === Qt.Key_Escape || k === Qt.Key_Menu || k === Qt.Key_Left) ctx.close()
      else if (k === Qt.Key_Down || (k === Qt.Key_Tab && !shift)) ctx.step(1)
      else if (k === Qt.Key_Up || k === Qt.Key_Backtab) ctx.step(-1)
      else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) ctx.trigger(ctx.current)
      event.accepted = true
      return
    }
    if (pending) {
      if (k === Qt.Key_Return || k === Qt.Key_Enter) runPower(pending)
      else if (k === Qt.Key_Escape) pending = null
      event.accepted = true
      return
    }
    if (gridMode && handleGridKey(event)) { event.accepted = true; return }
    switch (k) {
    case Qt.Key_Escape:
      if (searching) search.text = ""
      else AppMenuState.close()
      break
    case Qt.Key_Down: moveSelection(1); break
    case Qt.Key_Up: moveSelection(-1); break
    case Qt.Key_PageDown: moveSelection(8); break
    case Qt.Key_PageUp: moveSelection(-8); break
    case Qt.Key_Tab: cycleView(1); break
    case Qt.Key_Backtab: cycleView(-1); break
    case Qt.Key_Return:
    case Qt.Key_Enter:
      launch(results[list.currentIndex])
      break
    case Qt.Key_Menu:
      openContextForCurrent()
      break
    case Qt.Key_F10:
      if (shift) openContextForCurrent()
      else event.accepted = false
      return
    case Qt.Key_Home:
    case Qt.Key_End:
      if (!ctrl) { event.accepted = false; return }
      moveSelection(k === Qt.Key_Home ? -list.count : list.count)
      break
    case Qt.Key_P:
    case Qt.Key_D:
      if (!ctrl) { event.accepted = false; return }
      if (results[list.currentIndex]) store.toggleFavorite(results[list.currentIndex].id)
      break
    default:
      event.accepted = false
      return
    }
    event.accepted = true
  }

  // Arrows move in 2D, Alt+arrows or Ctrl+Shift+arrows move the tile,
  // PgUp/PgDn jump a page of rows, Enter launches. Returns true if handled.
  function handleGridKey(event) {
    const k = event.key
    const mods = event.modifiers
    const reorder = (mods & Qt.AltModifier) || ((mods & Qt.ControlModifier) && (mods & Qt.ShiftModifier))
    const dir = k === Qt.Key_Left ? [-1, 0] : k === Qt.Key_Right ? [1, 0]
              : k === Qt.Key_Up ? [0, -1] : k === Qt.Key_Down ? [0, 1] : null
    if (dir) {
      if (reorder) pinned.moveCurrent(dir[0], dir[1])
      else pinned.moveSelection(dir[0], dir[1])
      return true
    }
    switch (k) {
    case Qt.Key_PageDown: pinned.select(pinned.currentIndex + pinned.columns * pinned.visibleRows); return true
    case Qt.Key_PageUp: pinned.select(pinned.currentIndex - pinned.columns * pinned.visibleRows); return true
    case Qt.Key_Return:
    case Qt.Key_Enter: launch(pinned.currentEntry); return true
    case Qt.Key_P:
    case Qt.Key_D:
      if (!(mods & Qt.ControlModifier)) return false
      if (pinned.currentEntry) store.toggleFavorite(pinned.currentEntry.id)
      return true
    case Qt.Key_Home:
    case Qt.Key_End:
      if (!(mods & Qt.ControlModifier)) return false
      pinned.select(k === Qt.Key_Home ? 0 : pinned.count - 1)
      return true
    }
    return false
  }

  // ---- UI ----------------------------------------------------------------------
  Item {
    id: content
    anchors.fill: parent
    opacity: win.progress
    // Slides down from the bar, or up from the bottom.
    transform: Translate { y: (win.atBar ? win.progress - 1 : 1 - win.progress) * 10 }

    Rectangle {
      id: surface
      anchors.fill: parent
      color: Theme.popupBg
      radius: Theme.radius
      border.width: Theme.border
      border.color: Theme.borderColor
    }

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Theme.border + 8
      spacing: 8

      // Search field
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 34
        radius: Theme.innerRadius
        color: win.fieldBg
        border.width: 1
        border.color: search.activeFocus ? "#669a9488" : "#2e9a9488"

        Text {
          id: magnifier
          x: 10
          anchors.verticalCenter: parent.verticalCenter
          text: Theme.glyph(0xF0349)
          color: Theme.accent
          font.family: Theme.font
          font.pixelSize: 15
        }

        TextInput {
          id: search
          anchors.left: magnifier.right
          anchors.leftMargin: 10
          anchors.right: counter.left
          anchors.rightMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          color: Theme.text
          selectionColor: Theme.pressed
          selectedTextColor: Theme.text
          font.family: Theme.font
          font.pixelSize: Theme.fontSize + 1
          clip: true
          focus: true
          Keys.onPressed: e => win.handleKey(e)

          Text {
            visible: search.text === ""
            anchors.verticalCenter: parent.verticalCenter
            text: "Search apps…"
            color: Theme.faint
            font: search.font
          }
        }

        Text {
          id: counter
          anchors.right: parent.right
          anchors.rightMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          text: win.searching ? `${win.results.length} match${win.results.length === 1 ? "" : "es"}` : ""
          color: win.dimText
          font.family: Theme.font
          font.pixelSize: Theme.smallSize
        }
      }

      RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 8

        // Sidebar: views and categories
        ListView {
          id: sidebar
          Layout.preferredWidth: win.sidebarWidth
          Layout.fillHeight: true
          clip: true
          spacing: 1
          boundsBehavior: Flickable.StopAtBounds
          model: win.store.views
          delegate: Item {
            id: cat
            required property var modelData
            required property int index
            readonly property bool selected: win.view === modelData.key
            // A divider before the categories and before "Hidden".
            readonly property bool gapBefore: index === 3 || modelData.key === "hidden"
            width: ListView.view.width
            height: 28 + (gapBefore ? 9 : 0)

            Rectangle {
              visible: cat.gapBefore
              y: 4
              x: 6
              width: parent.width - 12
              height: 1
              color: Theme.divider
            }

            Item {
              anchors.bottom: parent.bottom
              width: parent.width
              height: 28

              Rectangle {
                anchors.fill: parent
                radius: Theme.innerRadius
                color: cat.selected ? (win.searching ? Theme.hover : Theme.pressed)
                     : catMouse.containsMouse ? Theme.hover : "transparent"
                Behavior on color { ColorAnimation { duration: 90 } }
              }
              Text {
                id: catIcon
                x: 8
                width: 18
                anchors.verticalCenter: parent.verticalCenter
                text: Theme.glyph(cat.modelData.glyph)
                color: cat.selected ? Theme.text : Theme.accent
                font.family: Theme.font
                font.pixelSize: Theme.iconSize
              }
              Text {
                anchors.left: catIcon.right
                anchors.leftMargin: 8
                anchors.right: catCount.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: cat.modelData.label
                color: cat.selected ? Theme.text : "#bfbbb3"
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
              }
              Text {
                id: catCount
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: cat.modelData.count > 0 ? cat.modelData.count : ""
                color: Theme.faint
                font.family: Theme.font
                font.pixelSize: Theme.smallSize - 1
              }
              MouseArea {
                id: catMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { win.setView(cat.modelData.key); search.forceActiveFocus() }
              }
            }
          }
        }

        Rectangle {
          Layout.preferredWidth: 1
          Layout.fillHeight: true
          color: Theme.divider
        }

        // App list
        ColumnLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          spacing: 4

          Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 20
            Text {
              anchors.left: parent.left
              anchors.leftMargin: 4
              anchors.verticalCenter: parent.verticalCenter
              text: win.searching
                ? `Results for “${win.query.trim()}”` + (win.view === "hidden" ? " · incl. hidden" : "")
                : win.view === "favorites" ? "Pinned" : win.viewInfo.label
              color: Theme.bone
              font.family: Theme.font
              font.pixelSize: Theme.smallSize
              font.bold: true
            }
            Text {
              anchors.right: allAppsPill.visible ? allAppsPill.left : parent.right
              anchors.rightMargin: allAppsPill.visible ? 10 : 4
              anchors.verticalCenter: parent.verticalCenter
              text: win.gridMode ? "drag or alt+arrows to reorder"
                                 : "↑↓ select  ⏎ launch  ⇥ section  ☰ options"
              color: Theme.faint
              font.family: Theme.font
              font.pixelSize: Theme.smallSize - 1
            }
            Pill {
              id: allAppsPill
              visible: win.view === "favorites" && !win.searching
              anchors.right: parent.right
              anchors.rightMargin: 2
              anchors.verticalCenter: parent.verticalCenter
              text: "All apps ›"
              onClicked: { win.setView("all"); search.forceActiveFocus() }
            }
          }

          FavoritesGrid {
            id: pinned
            visible: win.gridMode
            Layout.fillWidth: true
            Layout.fillHeight: true
            store: win.store
            onLaunchRequested: e => win.launch(e)
            onContextRequested: (i, x, y) => {
              const p = mapToItem(ctx, x, y)
              win.openContextForEntry(win.store.byId[order[i]], "favorites", p.x, p.y, false)
            }
          }

          // Win11 "Recommended": the last few launched apps under the pins.
          Column {
            visible: win.gridMode && win.recentPreview.length > 0
            Layout.fillWidth: true
            spacing: 4

            Rectangle { width: parent.width; height: 1; color: Theme.divider }
            Item {
              width: parent.width
              height: 22
              Text {
                anchors.left: parent.left
                anchors.leftMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                text: "Recent"
                color: Theme.bone
                font.family: Theme.font
                font.pixelSize: Theme.smallSize
                font.bold: true
              }
              Pill {
                anchors.right: parent.right
                anchors.rightMargin: 2
                anchors.verticalCenter: parent.verticalCenter
                text: "More ›"
                onClicked: { win.setView("recent"); search.forceActiveFocus() }
              }
            }
            Grid {
              id: recentGrid
              width: parent.width
              columns: 2
              columnSpacing: 4
              rowSpacing: 1
              Repeater {
                model: ScriptModel { values: win.recentPreview }
                delegate: AppRow {
                  width: (recentGrid.width - recentGrid.columnSpacing) / 2
                  height: 38
                  store: win.store
                  subtitle: win.relativeTime(win.store.launches[modelData.id]?.t)
                  showStar: false
                  onActivated: win.launch(modelData)
                  onContextRequested: (x, y) => {
                    const p = mapToItem(ctx, x, y)
                    win.openContextForEntry(modelData, "recent", p.x, p.y, false)
                  }
                }
              }
            }
          }

          ListView {
            id: list
            visible: !win.gridMode
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 1
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            currentIndex: 0
            model: ScriptModel { values: win.results }
            delegate: AppRow {
              width: list.width
              store: win.store
              current: ListView.isCurrentItem
              showSection: win.searching || win.view === "all" || win.view === "favorites" || win.view === "recent"
              showStar: win.view !== "favorites"
              onActivated: win.launch(modelData)
              onHoveredByMouse: if (!ctx.visible) list.currentIndex = index
              onContextRequested: (x, y) => {
                const p = mapToItem(ctx, x, y)
                win.openContextFor(index, p.x, p.y, false)
              }
            }

            // Thin scroll indicator
            Rectangle {
              visible: list.contentHeight > list.height
              anchors.right: parent.right
              width: 3
              radius: 1.5
              color: "#4d9a9488"
              y: list.visibleArea.yPosition * list.height
              height: Math.max(20, list.visibleArea.heightRatio * list.height)
            }

            Text {
              anchors.centerIn: parent
              width: parent.width - 60
              visible: list.count === 0
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.WordWrap
              lineHeight: 1.3
              color: win.dimText
              font.family: Theme.font
              font.pixelSize: Theme.fontSize
              text: win.searching ? `No apps match “${win.query.trim()}”`
                  : win.view === "favorites" ? "No favorites yet.\nRight-click an app (or Ctrl+P) to pin it here."
                  : win.view === "recent" ? "Nothing launched yet."
                  : "No apps here."
            }
          }
        }
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.divider
      }

      // Footer: user, settings shortcuts, power
      Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 36

        ClippingRectangle {
          id: avatar
          width: 30
          height: 30
          anchors.verticalCenter: parent.verticalCenter
          radius: Theme.radius
          color: "#2e9a9488"
          border.width: 1
          border.color: "#4d9a9488"

          Image {
            id: face
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(60, 60)
            source: session.avatar !== "" ? "file://" + session.avatar : ""
            visible: status === Image.Ready
          }
          Text {
            anchors.centerIn: parent
            visible: !face.visible
            text: (session.fullName || session.user || "?").charAt(0).toUpperCase()
            color: Theme.bone
            font.family: Theme.font
            font.pixelSize: 15
            font.bold: true
          }
        }

        Column {
          anchors.left: avatar.right
          anchors.leftMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          spacing: 1
          Text {
            text: session.fullName || session.user
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
          }
          Text {
            text: `${session.user}@${session.host}` + (session.uptime ? `  ·  up ${session.uptime}` : "")
            color: win.dimText
            font.family: Theme.font
            font.pixelSize: Theme.smallSize - 1
          }
        }

        // Normal footer buttons
        Row {
          id: buttons
          visible: !win.pending
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 2

          Text {
            anchors.verticalCenter: parent.verticalCenter
            rightPadding: 8
            text: win.hint
            color: win.dimText
            font.family: Theme.font
            font.pixelSize: Theme.smallSize
          }

          Repeater {
            model: session.tools
            delegate: IconButton {
              required property var modelData
              icon: Theme.glyph(modelData.glyph)
              color: Theme.accent
              onHoveredChanged: win.hint = hovered ? modelData.label : ""
              onClicked: { AppMenuState.close(); Quickshell.execDetached([modelData.cmd]) }
            }
          }

          Rectangle {
            visible: session.tools.length > 0
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 18
            color: Theme.divider
          }
          Item { visible: session.tools.length > 0; width: 4; height: 1 }

          Repeater {
            model: win.powerActions
            delegate: IconButton {
              required property var modelData
              icon: Theme.glyph(modelData.glyph)
              hoverColor: modelData.confirm ? "#408f4445" : Theme.hover
              onHoveredChanged: win.hint = hovered ? modelData.label : ""
              onClicked: { win.hint = ""; win.power(modelData) }
            }
          }
        }

        // Confirmation strip for log out / reboot / shut down
        Row {
          visible: !!win.pending
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 6

          Text {
            anchors.verticalCenter: parent.verticalCenter
            rightPadding: 6
            text: win.pending ? `${win.pending.verb} now?` : ""
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
          }
          Repeater {
            model: [
              { text: "Cancel", key: "esc", primary: false },
              { text: win.pending?.verb ?? "", key: "⏎", primary: true }
            ]
            delegate: Rectangle {
              id: cbtn
              required property var modelData
              width: cbtnRow.implicitWidth + 20
              height: 28
              radius: Theme.innerRadius
              color: cbtnMouse.pressed ? Theme.pressed
                   : modelData.primary ? (cbtnMouse.containsMouse ? "#998f4445" : "#738f4445")
                   : cbtnMouse.containsMouse ? Theme.hover : "transparent"
              border.width: 1
              border.color: modelData.primary ? "#cc8f4445" : "#4d9a9488"
              Row {
                id: cbtnRow
                anchors.centerIn: parent
                spacing: 8
                Text {
                  text: cbtn.modelData.text
                  color: Theme.text
                  font.family: Theme.font
                  font.pixelSize: Theme.fontSize
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: cbtn.modelData.key
                  color: Theme.faint
                  font.family: Theme.font
                  font.pixelSize: Theme.smallSize - 1
                }
              }
              MouseArea {
                id: cbtnMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: cbtn.modelData.primary ? win.runPower(win.pending) : (win.pending = null)
              }
            }
          }
        }
      }
    }

    ContextMenu {
      id: ctx
      anchors.fill: parent
      store: win.store
      onLaunched: AppMenuState.close()
      onVisibleChanged: if (!visible) search.forceActiveFocus()
    }
  }
}
