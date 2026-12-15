import QtQuick
import Quickshell

// Screenshots, colour picker and clipboard history (~/.local/bin/capture).
// Left click opens the menu; right click takes a region screenshot.
BarButton {
  id: root
  icon: Theme.glyph(0xF0100)
  active: popup.visible
  onClicked: b => {
    if (b === Qt.RightButton) run("region")
    else popup.toggle()
  }

  readonly property string capture: Quickshell.env("HOME") + "/.local/bin/capture"

  // Let the popup unmap before slurp / grim / hyprpicker grab the screen.
  function run(mode) {
    popup.visible = false
    Quickshell.execDetached(["sh", "-c", "sleep 0.25; exec \"$0\" \"$1\"", capture, mode])
  }

  Dropdown {
    id: popup
    target: root
    padding: 4
    Column {
      MenuItem {
        icon: Theme.glyph(0xF019E)
        text: "Region"
        trailing: "Super ⇧ S"
        onTriggered: root.run("region")
      }
      MenuItem {
        icon: Theme.glyph(0xF0E51)
        text: "Full screen"
        trailing: "Print"
        onTriggered: root.run("full")
      }
      MenuItem {
        icon: Theme.glyph(0xF03EB)
        text: "Region + annotate"
        trailing: "Super Print"
        onTriggered: root.run("annotate")
      }
      MenuItem {
        icon: Theme.glyph(0xF020A)
        text: "Color picker"
        trailing: "Super ⇧ C"
        onTriggered: root.run("pick")
      }
      MenuItem {
        icon: Theme.glyph(0xF014C)
        text: "Clipboard history"
        trailing: "Super ⇧ V"
        onTriggered: {
          popup.visible = false
          Quickshell.execDetached(["qs", "ipc", "call", "clipboard", "open"])
        }
      }
    }
  }
}
