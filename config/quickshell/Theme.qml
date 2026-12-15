pragma Singleton
import QtQuick
import Quickshell

// Batou: the same surface as the hypr-dock theme
// (~/.config/hypr-dock/themes/batou/style.css), with the live Hyprland
// geometry from ~/.config/hypr/modules/looknfeel.lua (rounding 4, gaps_out 6).
// Palette: ~/.local/share/themes-batou/colors.toml.
Singleton {
  // Type
  readonly property string font: "JetBrainsMono Nerd Font"
  readonly property int fontSize: 12
  readonly property int iconSize: 13
  readonly property int smallSize: 11

  // Geometry
  readonly property int gap: 6              // = Hyprland gaps_out
  readonly property int radius: 4           // = Hyprland decoration.rounding
  readonly property int innerRadius: 2      // hover/selection inside a rounded surface
  readonly property int border: 2           // = Hyprland border_size
  readonly property int contentHeight: 22
  readonly property int barHeight: contentHeight
  readonly property int edgePadding: 4
  readonly property int spacing: 2
  readonly property int iconSlot: 24
  readonly property int buttonPadding: 8
  readonly property int menuWidth: 240

  // Surfaces
  readonly property color bg: "#b8222220"          // rgba(34,34,32,0.72), dock #app
  readonly property color popupBg: "#f2222220"     // rgba(34,34,32,0.95), dock menu
  readonly property color borderColor: "#ee9a9488" // active_border start
  readonly property color hover: "#2e9a9488"       // dock button:hover (0.18)
  readonly property color pressed: "#529a9488"     // dock button:active (0.32)
  readonly property color divider: "#33bcb9b2"

  // Text and roles
  readonly property color text: "#d8d4cc"
  readonly property color textDim: "#80d8d4cc"
  readonly property color faint: "#605d5b"
  readonly property color accent: "#9a9488"
  readonly property color bone: "#c6c4b0"
  readonly property color urgent: "#e19e74"
  readonly property color warning: "#cc6528"
  readonly property color good: "#a5a297"
  readonly property color active: "#8f4445"

  readonly property int animMs: 200

  // Nerd Font glyphs above U+FFFF can't be written as "\uXXXX".
  function glyph(cp) { return String.fromCodePoint(cp) }
}
