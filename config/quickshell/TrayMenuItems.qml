import QtQuick
import Quickshell

// The entries of a tray item's DBus menu. Submenus expand inline (this file
// loads itself for them).
Column {
  id: root
  property var menu
  property var popup
  property int menuWidth: Theme.menuWidth

  QsMenuOpener { id: opener; menu: root.menu }

  Repeater {
    model: opener.children

    Item {
      id: entry
      required property var modelData
      property bool expanded: false
      width: root.menuWidth
      height: modelData.isSeparator ? 9 : row.height + (sub.item ? sub.item.height : 0)

      Rectangle {
        visible: entry.modelData.isSeparator
        anchors.verticalCenter: parent.verticalCenter
        x: 6
        width: parent.width - 12
        height: 1
        color: Theme.divider
      }

      MenuItem {
        id: row
        visible: !entry.modelData.isSeparator
        width: parent.width
        enabled: entry.modelData.enabled
        // DBus menu labels mark accelerators with "_".
        text: (entry.modelData.text || "").replace(/_(?!_)/g, "").replace(/__/g, "_")
        icon: entry.modelData.buttonType !== QsMenuButtonType.None && entry.modelData.checkState === Qt.Checked ? "" : ""
        trailing: entry.modelData.hasChildren ? (entry.expanded ? "" : "") : ""
        onTriggered: {
          if (entry.modelData.hasChildren) {
            entry.expanded = !entry.expanded
          } else {
            entry.modelData.triggered()
            if (root.popup) root.popup.visible = false
          }
        }
      }

      Loader {
        id: sub
        x: 12
        y: row.height
        active: entry.expanded
        source: "TrayMenuItems.qml"
        onLoaded: {
          item.menuWidth = root.menuWidth - 12
          item.popup = root.popup
          item.menu = entry.modelData
        }
      }
    }
  }
}
