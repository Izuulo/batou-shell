import QtQuick
import Quickshell
import Quickshell.Io

// Start-menu style app menu. Instantiate once from shell.qml:
//   import qs.appmenu
//   AppMenu {}
// Toggle from the bar with AppMenuState.toggle(screen), or over IPC:
//   qs ipc call appmenu toggle|open|close
Scope {
  id: root

  // Where favourites / hidden apps / launch history are kept.
  property alias statePath: data.statePath
  property alias terminal: data.terminal

  AppData { id: data }

  MenuPanel { store: data }

  IpcHandler {
    target: "appmenu"
    // From the keyboard (tap SUPER): floating in the lower centre.
    function toggle(): void { AppMenuState.toggle(null, "center") }
    function open(): void { AppMenuState.open(null, "center") }
    // Explicit placement: bar | center | dock.
    function toggleAt(placement: string): void { AppMenuState.toggle(null, placement) }
    function close(): void { AppMenuState.close() }
    // Open on a given monitor, e.g. `qs ipc call appmenu openOn <monitor>`.
    function openOn(monitor: string): void { AppMenuState.open(monitor, "center") }
    function isOpen(): bool { return AppMenuState.isOpen }
  }
}
