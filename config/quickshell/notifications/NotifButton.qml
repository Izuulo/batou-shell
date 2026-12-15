import QtQuick
import qs

// Bar bell: count of notifications in the history.
// Left: history panel. Right: do not disturb. Middle: clear all.
BarButton {
  id: root
  readonly property int count: NotifService.count

  minWidth: Theme.iconSlot
  active: panel.visible
  icon: NotifService.dnd ? Theme.glyph(0xF009B)
      : count > 0 ? Theme.glyph(0xF116B) : Theme.glyph(0xF009C)
  text: count > 0 && !NotifService.dnd ? String(count) : ""
  color: NotifService.dnd ? Theme.faint : Theme.text

  onClicked: b => {
    if (b === Qt.RightButton) NotifService.dnd = !NotifService.dnd
    else if (b === Qt.MiddleButton) NotifService.clearAll()
    else panel.toggle()
  }

  Dropdown {
    id: panel
    target: root
    padding: 6

    Column {
      spacing: 6

      Item {
        width: 380
        height: 24
        Text {
          anchors.verticalCenter: parent.verticalCenter
          x: 4
          text: "Notifications"
          color: Theme.text
          font.family: Theme.font
          font.pixelSize: Theme.fontSize + 1
          font.weight: Font.Medium
        }
        Row {
          anchors.right: parent.right
          height: parent.height
          spacing: 2
          BarButton {
            implicitHeight: 24
            icon: NotifService.dnd ? Theme.glyph(0xF009B) : Theme.glyph(0xF009C)
            text: NotifService.dnd ? "Silenced" : "Silence"
            iconSize: Theme.fontSize
            fontSize: Theme.smallSize
            padding: 6
            minWidth: 0
            active: NotifService.dnd
            onClicked: NotifService.dnd = !NotifService.dnd
          }
          BarButton {
            implicitHeight: 24
            visible: root.count > 0
            icon: ""
            text: "Clear"
            iconSize: Theme.fontSize
            fontSize: Theme.smallSize
            padding: 6
            minWidth: 0
            onClicked: NotifService.clearAll()
          }
        }
      }

      Text {
        visible: root.count === 0
        width: 380
        height: 60
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: "No notifications"
        color: Theme.faint
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
      }

      ListView {
        visible: root.count > 0
        width: 380
        height: Math.min(contentHeight, 600)
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: NotifService.tracked.slice().reverse()
        delegate: NotificationCard {
          required property var modelData
          notif: modelData
          popup: false
        }
      }
    }
  }
}
