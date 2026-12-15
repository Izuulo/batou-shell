import QtQuick

// Thin vertical separator between bar groups.
Item {
  property int lineHeight: 12
  property color lineColor: Theme.divider
  implicitWidth: 9
  implicitHeight: Theme.contentHeight
  Rectangle {
    anchors.centerIn: parent
    width: 1
    height: parent.lineHeight
    color: parent.lineColor
  }
}
