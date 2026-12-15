import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// Bar cup: click to keep the screens on (no idle screen-off) until clicked
// again. Dim when off, bone-coloured when on.
BarButton {
  id: root
  // The bar window that carries the inhibitor.
  required property var window

  minWidth: Theme.iconSlot
  active: Caffeine.on
  icon: Caffeine.on ? Theme.glyph(0xF0176) : Theme.glyph(0xF06CA)
  color: Caffeine.on ? Theme.bone : Theme.textDim

  onClicked: b => { if (b === Qt.LeftButton) Caffeine.on = !Caffeine.on }

  IdleInhibitor {
    window: root.window
    enabled: Caffeine.on
  }
}
