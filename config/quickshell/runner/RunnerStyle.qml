pragma Singleton
import QtQuick
import Quickshell
import qs

// Runner-only geometry and colours, on top of the shared Batou Theme.
// Mirrors ~/.config/wofi/style.css (the launcher this replaces).
Singleton {
  readonly property int width: 520
  readonly property int padding: 10          // wofi #outer-box
  readonly property int rowHeight: 32        // 20px icon + 2 * 5px padding + 2
  readonly property int rowPadding: 8        // wofi #entry padding 5px 8px
  readonly property int iconSize: 20         // wofi image_size
  readonly property int iconGap: 8           // wofi #entry #text margin-left
  readonly property int maxRows: 10
  readonly property int fontSize: 13         // wofi * font-size
  readonly property int smallSize: 11

  readonly property color inputBg: "#121212"
  readonly property color inputBorder: "#383735"
  readonly property color inputBorderFocus: Theme.accent
  readonly property int inputRadius: 2

  readonly property color selected: Theme.pressed      // rgba(154,148,136,0.32)
  readonly property color hover: Theme.hover           // rgba(154,148,136,0.18)
  readonly property color textSelected: "#f0ece4"
  readonly property color dim: "#8a8575"

  readonly property int openMs: 150
}
