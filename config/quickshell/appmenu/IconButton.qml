import QtQuick
import qs

// Square glyph button for the menu footer. `label` feeds the footer hint.
Item {
  id: root
  property string icon: ""
  property string label: ""
  property color color: Theme.text
  property color hoverColor: Theme.hover
  property bool active: false
  property int size: 30
  readonly property alias hovered: mouse.containsMouse
  signal clicked()

  implicitWidth: size
  implicitHeight: size

  Rectangle {
    anchors.fill: parent
    radius: Theme.innerRadius
    color: mouse.pressed ? Theme.pressed
         : (mouse.containsMouse || root.active) ? root.hoverColor : "transparent"
    Behavior on color { ColorAnimation { duration: 120 } }
  }

  Text {
    anchors.centerIn: parent
    text: root.icon
    color: root.color
    font.family: Theme.font
    font.pixelSize: 15
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
