pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Caffeine: while on, every bar holds a Wayland idle inhibitor, so hypridle
// (~/.config/hypr/hypridle.conf) never turns the screens off.
// `qs ipc call caffeine toggle` flips it too. Not kept across restarts.
Singleton {
  id: root
  property bool on: false

  IpcHandler {
    target: "caffeine"
    function toggle(): void { root.on = !root.on }
    function enable(): void { root.on = true }
    function disable(): void { root.on = false }
    function status(): bool { return root.on }
  }
}
