import QtQuick
import Quickshell.Widgets
import qs

// An app's theme icon, or a lettered tile when the theme has none.
Item {
  id: root
  property var entry: null
  property string source: ""
  property int size: 28

  implicitWidth: size
  implicitHeight: size

  IconImage {
    id: img
    anchors.fill: parent
    source: root.source
    asynchronous: true
    visible: root.source !== "" && status !== Image.Error
  }

  Rectangle {
    anchors.fill: parent
    visible: !img.visible
    radius: Theme.innerRadius
    color: "#2e9a9488"
    border.width: 1
    border.color: "#4d9a9488"
    Text {
      anchors.centerIn: parent
      text: (root.entry?.name ?? "?").charAt(0).toUpperCase()
      color: Theme.bone
      font.family: Theme.font
      font.pixelSize: Math.round(root.size * 0.5)
      font.bold: true
    }
  }
}
