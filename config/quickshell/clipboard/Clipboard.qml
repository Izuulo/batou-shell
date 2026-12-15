import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.runner
import "../runner/Fuzzy.js" as Fuzzy

// Clipboard history (cliphist), Windows 11 Win+V style. Centred on the
// focused monitor, styled like the runner.
//   qs ipc call clipboard toggle | open | close
// Type to search; ↵ / click copies and closes; Del removes the entry;
// "Clear all" wipes the history (asks for a second click); Esc closes.
// The overlay only exists (and only takes the keyboard) while it's shown.
Scope {
  id: root

  property bool shown: false
  property var entries: []          // { kind: "text"|"image", id, text, file, info }
  property var results: []
  property int current: 0
  property string query: ""
  property bool confirmClear: false
  property bool loading: false
  property var targetScreen: Quickshell.screens.length ? Quickshell.screens[0] : null

  readonly property string listScript: Quickshell.env("HOME") + "/.config/quickshell/clipboard/list.sh"

  IpcHandler {
    target: "clipboard"
    function toggle(): void { if (root.shown) root.close(); else root.open() }
    function open(): void { root.open() }
    function close(): void { root.close() }
  }

  // ---------------------------------------------------------------- data
  Process {
    id: lister
    command: ["sh", root.listScript]
    stdout: StdioCollector {
      onStreamFinished: root.parse(this.text)
    }
    onExited: root.loading = false
  }

  function reload() {
    if (lister.running) return
    loading = true
    lister.running = true
  }

  function parse(out) {
    const list = []
    for (const line of out.split("\n")) {
      if (line === "") continue
      const p = line.split("\t")
      if (p[0] === "I" && p.length >= 3)
        list.push({ kind: "image", id: p[1], file: p[2], info: p.slice(3).join("\t"),
                    text: "image " + p.slice(3).join(" ") })
      else if (p[0] === "T" && p.length >= 3)
        list.push({ kind: "text", id: p[1], text: p.slice(2).join("\t") })
    }
    entries = list
    recompute()
  }

  function recompute() {
    const q = query.trim().toLowerCase()
    if (q === "") results = entries
    else results = entries
      .map((e, i) => ({ e: e, i: i, s: Fuzzy.scoreOne(q, e.text.toLowerCase(), true) }))
      .filter(x => x.s > 0)
      .sort((a, b) => b.s - a.s || a.i - b.i)
      .map(x => x.e)
    current = Math.min(current, Math.max(0, results.length - 1))
    if (q !== "") current = 0
  }

  onQueryChanged: { confirmClear = false; recompute() }

  // ---------------------------------------------------------------- open/close
  function open() {
    const mon = Hyprland.focusedMonitor
    const scr = mon ? Quickshell.screens.find(s => s.name === mon.name) : null
    if (scr) targetScreen = scr
    confirmClear = false
    current = 0
    input.text = ""
    query = ""
    shown = true
    reload()
    openAnim.restart()
    input.forceActiveFocus()
  }

  function close() {
    shown = false
    confirmClear = false
  }

  // ---------------------------------------------------------------- actions
  function copy(i) {
    const e = results[i]
    if (!e) return
    close()
    Quickshell.execDetached(["sh", "-c", "printf '%s\\t\\n' \"$1\" | cliphist decode | wl-copy", "_", e.id])
  }

  function remove(i) {
    const e = results[i]
    if (!e) return
    Quickshell.execDetached(["sh", "-c", "printf '%s\\t\\n' \"$1\" | cliphist delete", "_", e.id])
    entries = entries.filter(x => x.id !== e.id)
    recompute()
  }

  function clearAll() {
    if (!confirmClear) { confirmClear = true; return }
    confirmClear = false
    Quickshell.execDetached(["cliphist", "wipe"])
    entries = []
    recompute()
  }

  function move(d) {
    const n = results.length
    if (n === 0) return
    current = ((current + d) % n + n) % n
  }

  onCurrentChanged: if (current >= 0 && current < list.count) list.positionViewAtIndex(current, ListView.Contain)

  // ---------------------------------------------------------------- window
  PanelWindow {
    id: win
    visible: root.shown
    screen: root.targetScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "quickshell-clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Outside click closes.
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      onClicked: root.close()
    }

    readonly property int listMax: 460

    Rectangle {
      id: card
      width: 460
      height: body.implicitHeight + 2 * (RunnerStyle.padding + Theme.border)
      x: Math.round((parent.width - width) / 2)
      y: Math.round((parent.height - (win.listMax + 120)) / 2)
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

        // Header: title + clear all
        Item {
          width: parent.width
          height: 22
          Text {
            x: 2
            anchors.verticalCenter: parent.verticalCenter
            text: Theme.glyph(0xF014C) + "  Clipboard"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: RunnerStyle.fontSize
          }
          Rectangle {
            id: clearBtn
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 20
            width: clearText.implicitWidth + 16
            radius: Theme.innerRadius
            visible: root.entries.length > 0
            color: clearMouse.pressed ? Theme.pressed
                 : (clearMouse.containsMouse || root.confirmClear) ? Theme.hover : "transparent"
            Text {
              id: clearText
              anchors.centerIn: parent
              text: root.confirmClear ? "Click again to clear" : "Clear all"
              color: root.confirmClear ? Theme.urgent : Theme.textDim
              font.family: Theme.font
              font.pixelSize: RunnerStyle.smallSize
            }
            MouseArea {
              id: clearMouse
              anchors.fill: parent
              hoverEnabled: true
              onClicked: root.clearAll()
            }
          }
        }

        Item { width: 1; height: 6 }

        // Search field
        Rectangle {
          width: parent.width
          height: 30
          color: RunnerStyle.inputBg
          radius: RunnerStyle.inputRadius
          border.width: 1
          border.color: input.activeFocus ? RunnerStyle.inputBorderFocus : RunnerStyle.inputBorder

          Text {
            id: searchGlyph
            x: 9
            width: 14
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: Theme.glyph(0xF0349)
            color: Theme.faint
            font.family: Theme.font
            font.pixelSize: 13
          }

          TextInput {
            id: input
            anchors.left: searchGlyph.right
            anchors.leftMargin: 8
            anchors.right: parent.right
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
              text: "Search clipboard history"
              color: Theme.faint
              font: input.font
            }

            Keys.onPressed: e => {
              const ctrl = e.modifiers & Qt.ControlModifier
              const k = e.key
              if (k === Qt.Key_Escape) root.close()
              else if (k === Qt.Key_Return || k === Qt.Key_Enter) root.copy(root.current)
              else if (k === Qt.Key_Down || k === Qt.Key_Tab) root.move(1)
              else if (k === Qt.Key_Up || k === Qt.Key_Backtab) root.move(-1)
              else if (ctrl && (k === Qt.Key_J || k === Qt.Key_N)) root.move(1)
              else if (ctrl && (k === Qt.Key_K || k === Qt.Key_P)) root.move(-1)
              else if (k === Qt.Key_Delete && input.cursorPosition === input.text.length) root.remove(root.current)
              else return
              e.accepted = true
            }
          }
        }

        Item { width: 1; height: 8 }

        ListView {
          id: list
          width: parent.width
          height: Math.max(40, Math.min(contentHeight, win.listMax))
          model: root.results
          clip: true
          spacing: 2
          boundsBehavior: Flickable.StopAtBounds

          delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool selected: index === root.current
            width: list.width
            height: modelData.kind === "image" ? 84 : Math.min(textItem.implicitHeight, 52) + 14
            radius: Theme.innerRadius
            color: rowMouse.pressed ? Theme.pressed
                 : row.selected ? RunnerStyle.selected
                 : rowMouse.containsMouse ? RunnerStyle.hover : "transparent"

            MouseArea {
              id: rowMouse
              anchors.fill: parent
              hoverEnabled: true
              acceptedButtons: Qt.LeftButton | Qt.MiddleButton
              onClicked: m => {
                if (m.button === Qt.MiddleButton) root.remove(row.index)
                else root.copy(row.index)
              }
              onEntered: root.current = row.index
            }

            Text {
              id: textItem
              visible: row.modelData.kind === "text"
              x: RunnerStyle.rowPadding
              y: 7
              width: parent.width - x - delBtn.width - 8
              text: row.modelData.kind === "text" ? row.modelData.text : ""
              wrapMode: Text.WrapAnywhere
              maximumLineCount: 3
              elide: Text.ElideRight
              textFormat: Text.PlainText
              color: row.selected ? RunnerStyle.textSelected : Theme.text
              font.family: Theme.font
              font.pixelSize: RunnerStyle.fontSize
            }

            Image {
              id: thumb
              visible: row.modelData.kind === "image"
              x: RunnerStyle.rowPadding
              anchors.verticalCenter: parent.verticalCenter
              width: Math.min(200, sourceSize.width > 0 ? sourceSize.width * 70 / Math.max(1, sourceSize.height) : 120)
              height: 70
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              cache: false
              sourceSize.height: 140
              source: row.modelData.kind === "image" ? "file://" + row.modelData.file : ""
            }
            Text {
              visible: row.modelData.kind === "image"
              anchors.left: thumb.right
              anchors.leftMargin: 10
              anchors.verticalCenter: parent.verticalCenter
              text: row.modelData.info || "image"
              color: RunnerStyle.dim
              font.family: Theme.font
              font.pixelSize: RunnerStyle.smallSize
            }

            // Per-entry delete, shown on hover / selection.
            Rectangle {
              id: delBtn
              anchors.right: parent.right
              anchors.rightMargin: 6
              anchors.top: parent.top
              anchors.topMargin: 5
              width: 20; height: 20
              radius: Theme.innerRadius
              opacity: (rowMouse.containsMouse || delMouse.containsMouse || row.selected) ? 1 : 0
              color: delMouse.pressed ? Theme.pressed : delMouse.containsMouse ? Theme.hover : "transparent"
              Text {
                anchors.centerIn: parent
                text: Theme.glyph(0xF0156)
                color: delMouse.containsMouse ? Theme.urgent : Theme.textDim
                font.family: Theme.font
                font.pixelSize: Theme.iconSize
              }
              MouseArea {
                id: delMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.remove(row.index)
              }
            }
          }

          Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: root.loading ? "Loading…"
                : root.entries.length === 0 ? "Clipboard history is empty" : "No matches"
            color: RunnerStyle.dim
            font.family: Theme.font
            font.pixelSize: RunnerStyle.fontSize
          }
        }

        Item { width: 1; height: 6 }

        Item {
          width: parent.width
          height: 16
          Text {
            x: RunnerStyle.rowPadding
            width: parent.width - 2 * x
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: "↵ copy   del remove   esc close"
            color: Theme.faint
            font.family: Theme.font
            font.pixelSize: RunnerStyle.smallSize
          }
        }
      }
    }
  }
}
