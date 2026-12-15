import QtQuick
import Quickshell.Hyprland

// The workspaces on this monitor as kanji numerals: the
// current one as the square glyph, empty ones dimmed, urgent ones peach.
// Scroll = previous/next workspace on this monitor (like SUPER + scroll).
Item {
  id: root
  property var monitor
  readonly property var kanji: ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
  readonly property var list: Hyprland.workspaces.values.filter(
    w => w.id > 0 && monitor && w.monitor === monitor)

  implicitWidth: row.implicitWidth
  implicitHeight: Theme.contentHeight

  // Quickshell only credits workspace switches to the focused monitor;
  // refresh so the other bar follows too.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (["workspacev2", "moveworkspacev2", "focusedmon", "changeworkspaceid",
           "monitoraddedv2", "monitorremovedv2"].indexOf(event.name) !== -1)
        Hyprland.refreshMonitors()
    }
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.NoButton
    property int acc: 0
    onWheel: w => {
      acc += w.angleDelta.y
      if (Math.abs(acc) < 120) return
      const dir = acc < 0 ? "m+1" : "m-1"   // scroll down = next
      acc = 0
      if (root.monitor && !root.monitor.focused)
        Hyprland.dispatch('hl.dsp.focus({ monitor = "' + root.monitor.name + '" })')
      Hyprland.dispatch('hl.dsp.focus({ workspace = "' + dir + '" })')
    }
  }

  Row {
    id: row
    height: parent.height
    spacing: 0

    Repeater {
      model: root.list
      BarButton {
        required property var modelData
        readonly property bool current: root.monitor && root.monitor.activeWorkspace === modelData
        readonly property bool occupied: modelData.toplevels.values.length > 0

        text: current ? Theme.glyph(0xF14FB)
            : modelData.id <= 10 ? root.kanji[modelData.id - 1] : String(modelData.id)
        fontSize: current ? Theme.iconSize : Theme.fontSize
        color: modelData.urgent ? Theme.urgent : Theme.text
        opacity: current || occupied ? 1 : 0.5
        onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + modelData.id + " })")
      }
    }
  }
}
