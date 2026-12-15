import QtQuick
import Quickshell.Hyprland
import Quickshell.Io

// The live tray (special:livetray, ~/.config/hypr/modules/livetray.lua) as 特 in front of the workspaces.
// The square glyph while it's open on this monitor, dimmed while empty.
BarButton {
  id: root
  property var monitor
  readonly property string workspaceName: "special:livetray"
  readonly property string monitorName: monitor ? monitor.name : ""

  // The special workspace each monitor shows, by connector name.
  property var shownSpecials: ({})
  readonly property bool shown: shownSpecials[monitorName] === workspaceName
  readonly property bool occupied: Hyprland.workspaces.values.some(
    w => w.name === workspaceName && w.toplevels.values.length > 0)

  text: shown ? Theme.glyph(0xF14FB) : "特"
  fontSize: shown ? Theme.iconSize : Theme.fontSize
  opacity: shown || occupied ? 1 : 0.5

  onClicked: {
    if (monitor && !monitor.focused)
      Hyprland.dispatch('hl.dsp.focus({ monitor = "' + monitorName + '" })')
    // A global Lua function, passed by reference (no parentheses):
    // hyprctl dispatch runs `return hl.dispatch(X)`.
    Hyprland.dispatch("livetray_toggle")
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      // "special:livetray,<monitor>" when it opens, ",<monitor>" when it closes.
      if (event.name !== "activespecial") return
      const data = String(event.data)
      const comma = data.lastIndexOf(",")
      const next = Object.assign({}, root.shownSpecials)
      next[data.slice(comma + 1)] = data.slice(0, comma)
      root.shownSpecials = next
    }
  }

  // Events only report changes, so read the starting state once.
  Process {
    running: true
    command: ["hyprctl", "monitors", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const next = {}
          JSON.parse(text).forEach(m => next[m.name] = m.specialWorkspace ? m.specialWorkspace.name : "")
          root.shownSpecials = Object.assign(next, root.shownSpecials)
        } catch (e) {
          console.warn("SpecialWorkspace: could not read monitors:", e)
        }
      }
    }
  }
}
