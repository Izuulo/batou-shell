//@ pragma UseQApplication
//@ pragma NativeTextRendering
//@ pragma IconTheme Yaru-yellow-dark
import QtQuick
import Quickshell
import Quickshell.Io
import qs.notifications
import qs.osd
import qs.runner
import qs.appmenu
import qs.dock
import qs.polkit
import qs.clipboard

// Batou top bar. One Bar per screen; `qs ipc call bar toggle` hides/shows them.
ShellRoot {
  id: root
  property bool barsVisible: true

  Variants {
    model: Quickshell.screens
    delegate: Component {
      Bar { shown: root.barsVisible }
    }
  }

  Notifications {}
  // OSD card 72px above the bottom edge: just clear of the dock (56px + 6px gap).
  Osd { bottomOffset: 72 }
  Runner {}
  AppMenu {}
  Dock {}
  PolkitDialog {}
  Clipboard {}

  IpcHandler {
    target: "bar"
    function toggle(): void { root.barsVisible = !root.barsVisible }
  }
}
