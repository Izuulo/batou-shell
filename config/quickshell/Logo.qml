import QtQuick
import Quickshell
import qs.appmenu

// Arch logo (Nerd Font glyph).
// Left: app menu (~/.config/quickshell/appmenu) on this monitor. Right: terminal.
BarButton {
  icon: ""
  iconSize: 15
  active: AppMenuState.isOpen
  onClicked: b => b === Qt.RightButton ? Quickshell.execDetached(["kitty"])
                                       : AppMenuState.toggle(QsWindow.window ? QsWindow.window.screen : null, "bar")
}
