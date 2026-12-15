import QtQuick
import Quickshell

// Glyph + percentage; warning colour from 80 %. Click: htop.
BarButton {
  property real value: 0
  minWidth: 0
  text: String(Math.round(value * 100)).padStart(2, " ") + "%"
  color: value >= 0.9 ? Theme.urgent : value >= 0.8 ? Theme.warning : Theme.text
  onClicked: Quickshell.execDetached(["kitty", "-e", "htop"])
}
