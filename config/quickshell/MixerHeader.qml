import QtQuick

// Section header row in the volume mixer.
Item {
  property string label
  property string value
  width: Theme.menuWidth
  height: 24
  Text {
    x: 8
    anchors.verticalCenter: parent.verticalCenter
    text: parent.label
    color: Theme.accent
    font.family: Theme.font
    font.pixelSize: Theme.smallSize
  }
  Text {
    anchors.right: parent.right
    anchors.rightMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    text: parent.value
    color: Theme.textDim
    font.family: Theme.font
    font.pixelSize: Theme.smallSize
  }
}
