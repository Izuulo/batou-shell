import QtQuick
import qs

// Small rounded text button, e.g. "All apps ›" next to a section header.
Rectangle {
  id: root
  property string text: ""
  signal clicked()

  implicitWidth: label.implicitWidth + 18
  implicitHeight: 20
  radius: Theme.innerRadius
  color: mouse.pressed ? Theme.pressed : mouse.containsMouse ? Theme.hover : "#14d8d4cc"
  border.width: 1
  border.color: "#339a9488"
  Behavior on color { ColorAnimation { duration: 90 } }

  Text {
    id: label
    anchors.centerIn: parent
    text: root.text
    color: Theme.text
    font.family: Theme.font
    font.pixelSize: Theme.smallSize - 1
  }
  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
