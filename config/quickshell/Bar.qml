import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.notifications
import qs.idle

// One bar per screen. Layout:
//   left   logo · live tray · workspaces · window title
//   center clock (centred) · media
//   right  tray · bluetooth · network · volume · cpu · memory · power
PanelWindow {
  id: bar
  required property var modelData
  property bool shown: true
  readonly property var monitor: Hyprland.monitorFor(modelData)

  screen: modelData
  visible: shown
  anchors { top: true; left: true; right: true }
  margins { top: Theme.gap; left: Theme.gap; right: Theme.gap }
  implicitHeight: Theme.barHeight
  color: "transparent"

  // Matched by the blur layer rule in ~/.config/hypr/modules/bar.lua.
  WlrLayershell.namespace: "quickshell-bar"
  WlrLayershell.layer: WlrLayer.Top

  Rectangle {
    anchors.fill: parent
    color: Theme.bg
    radius: Theme.radius

    Item {
      id: content
      anchors.fill: parent
      anchors.leftMargin: Theme.edgePadding
      anchors.rightMargin: Theme.edgePadding

      Row {
        id: left
        anchors.left: parent.left
        height: parent.height
        spacing: Theme.spacing

        Logo {}
        SpecialWorkspace { monitor: bar.monitor }
        Workspaces { monitor: bar.monitor }
        Divider { visible: title.visible }
        WindowTitle {
          id: title
          monitor: bar.monitor
          maxTextWidth: Math.max(0, Math.min(520, clock.x - left.x - x - 2 * padding - 24))
        }
      }

      Clock {
        id: clock
        anchors.centerIn: parent
      }

      Media {
        anchors.left: clock.right
        anchors.leftMargin: Theme.spacing
        maxTextWidth: Math.max(0, Math.min(340, right.x - x - 80))
      }

      Row {
        id: right
        anchors.right: parent.right
        height: parent.height
        spacing: Theme.spacing

        Tray { id: tray }
        // Barely visible line between the tray and bluetooth, only with tray icons.
        Divider {
          visible: tray.implicitWidth > 0
          lineHeight: 10
          lineColor: "#1fbcb9b2"   // #bcb9b2 at 12 %
        }
        BluetoothButton {}
        NetworkButton {}
        Volume {}
        Stat {
          icon: Theme.glyph(0xF035B)
          value: SysStats.cpu
        }
        Stat {
          icon: ""
          value: SysStats.mem
        }
        CaptureButton {}
        CaffeineButton { window: bar }
        NotifButton {}
        PowerMenu {}
      }
    }
  }
}
