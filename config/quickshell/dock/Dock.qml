import QtQuick
import Quickshell
import Quickshell.Io

// macOS-style dock, one per screen. Instantiate from shell.qml with
// `import qs.dock` + `Dock {}`.
//
//   qs ipc call dock toggle          enable/disable the dock
//   qs ipc call dock show | hide
//   qs ipc call dock reveal          slide it in until the cursor leaves it
//   qs ipc call dock setAutohide false   keep it always visible
//   qs ipc call dock pin <class-or-desktop-id> | unpin <...>
//   qs ipc call dock status
Scope {
  id: root

  PersistentProperties {
    id: state
    reloadableId: "quickshell-dock"
    property bool enabled: true
    property bool autohide: true
  }

  property alias enabled: state.enabled
  property alias autohide: state.autohide
  property int revealSerial: 0

  Variants {
    id: docks
    model: Quickshell.screens
    delegate: Component {
      DockWindow {
        dockEnabled: root.enabled
        autohide: root.autohide
        revealSerial: root.revealSerial
      }
    }
  }

  IpcHandler {
    target: "dock"
    function toggle(): void { root.enabled = !root.enabled }
    function show(): void { root.enabled = true }
    function hide(): void { root.enabled = false }
    function reveal(): void { root.enabled = true; root.revealSerial++ }
    function setAutohide(on: bool): void { root.autohide = on }
    function pin(id: string): void { DockService.pinId(id) }
    function unpin(id: string): void { DockService.unpinId(id) }
    function status(): string {
      return JSON.stringify({
        enabled: root.enabled, autohide: root.autohide,
        screens: docks.instances.map(w => ({ screen: w.screen.name, shown: w.shown, overlapped: w.overlapped })),
        pinned: DockService.pinned,
        apps: DockService.apps.map(a => ({ key: a.key, name: a.name, windows: a.windows.length, active: a.active }))
      })
    }
  }
}
