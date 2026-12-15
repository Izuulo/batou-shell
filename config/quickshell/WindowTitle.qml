import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland

// Title of the focused window, only on the focused monitor's bar.
BarButton {
  id: root
  property var monitor
  readonly property var toplevel: ToplevelManager.activeToplevel
  readonly property bool here: monitor && Hyprland.focusedMonitor === monitor

  visible: here && toplevel !== null && text !== ""
  interactive: false
  minWidth: 0
  padding: 4
  color: Theme.text
  text: toplevel ? (toplevel.title || toplevel.appId || "") : ""
}
