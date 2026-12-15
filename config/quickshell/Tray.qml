import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray

// Status notifier items. Left: activate. Middle: secondary. Right: menu
// (themed, see TrayMenuItems.qml). Scroll goes to the item.
Row {
  id: root
  height: Theme.contentHeight
  spacing: 0

  Repeater {
    model: SystemTray.items

    BarButton {
      id: item
      required property SystemTrayItem modelData
      visible: modelData.status !== Status.Passive
      scrollable: true
      active: menu.visible

      IconImage {
        anchors.centerIn: parent
        implicitSize: 15
        source: item.modelData.icon
        asynchronous: true
      }

      onClicked: b => {
        if (b === Qt.MiddleButton) modelData.secondaryActivate()
        else if (b === Qt.RightButton || modelData.onlyMenu) { if (modelData.hasMenu) menu.toggle() }
        else modelData.activate()
      }
      onScrolled: s => modelData.scroll(s, false)

      Dropdown {
        id: menu
        target: item
        padding: 4
        TrayMenuItems {
          menu: item.modelData.menu
          popup: menu
        }
      }
    }
  }
}
