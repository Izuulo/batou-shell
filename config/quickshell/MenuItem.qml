import QtQuick

// One row in a Dropdown.
Item {
  id: root
  property string icon: ""
  property string text: ""
  property string trailing: ""
  property bool highlighted: false
  signal triggered()

  implicitWidth: Theme.menuWidth
  implicitHeight: 26

  Rectangle {
    anchors.fill: parent
    radius: Theme.innerRadius
    color: mouse.pressed ? Theme.pressed
         : (mouse.containsMouse || root.highlighted) ? Theme.hover : "transparent"
  }

  Text {
    id: iconText
    x: 8
    width: 16
    anchors.verticalCenter: parent.verticalCenter
    text: root.icon
    color: root.enabled ? Theme.text : Theme.faint
    font.family: Theme.font
    font.pixelSize: Theme.iconSize
  }

  Text {
    anchors.left: iconText.right
    anchors.leftMargin: 6
    anchors.right: trail.left
    anchors.rightMargin: 6
    anchors.verticalCenter: parent.verticalCenter
    elide: Text.ElideRight
    text: root.text
    color: root.enabled ? Theme.text : Theme.faint
    font.family: Theme.font
    font.pixelSize: Theme.fontSize
  }

  Text {
    id: trail
    anchors.right: parent.right
    anchors.rightMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    text: root.trailing
    color: Theme.textDim
    font.family: Theme.font
    font.pixelSize: Theme.fontSize
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    onClicked: root.triggered()
  }
}
