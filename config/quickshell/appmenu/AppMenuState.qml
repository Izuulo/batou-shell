pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Open/closed state of the app menu, shared by the AppMenu panel, its IPC
// handler and anything in the bar that wants to toggle it, e.g. Logo.qml:
//   import qs.appmenu
//   onClicked: AppMenuState.toggle(QsWindow.window.screen)
Singleton {
  id: root

  property bool isOpen: false
  property var screen: null           // ShellScreen the menu shows on
  // Where it opens: "bar" (under the logo, top left), "center" (floating
  // in the lower centre; SUPER) or "dock" (just above the dock, which then
  // stays up while the menu is open).
  property string placement: "bar"
  property real closedAt: 0

  function focusedScreen() {
    const name = Hyprland.focusedMonitor?.name ?? ""
    return Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0] ?? null
  }

  // `target` may be a ShellScreen, a monitor name, or nothing (= focused monitor).
  function resolve(target) {
    if (target && typeof target === "object") return target
    if (typeof target === "string" && target !== "")
      return Quickshell.screens.find(s => s.name === target) ?? focusedScreen()
    return focusedScreen()
  }

  function open(target, where) {
    const s = resolve(target)
    if (isOpen && screen === s) return
    screen = s
    placement = where || "bar"
    isOpen = true
  }

  function close() {
    if (!isOpen) return
    isOpen = false
    closedAt = Date.now()
  }

  // An outside click on the bar button closes the menu (focus grab) right
  // before the same click toggles it; don't reopen it straight away.
  function toggle(target, where) {
    if (isOpen) close()
    else if (Date.now() - closedAt > 300) open(target, where)
  }
}
