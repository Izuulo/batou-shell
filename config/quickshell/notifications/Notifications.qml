import QtQuick
import Quickshell
import Quickshell.Io

// Notification daemon entry point (instantiated once from shell.qml).
//   qs ipc call notifications toggleDnd | clear | hidePopups
Scope {
  NotificationPopups {}

  IpcHandler {
    target: "notifications"
    function toggleDnd(): void { NotifService.dnd = !NotifService.dnd }
    function clear(): void { NotifService.clearAll() }
    function hidePopups(): void { NotifService.hidePopups() }
  }
}
