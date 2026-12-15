import QtQuick
import qs

// One app in the menu's list.
Item {
  id: row
  required property var modelData
  required property int index
  property var store
  property bool current: false
  property bool showSection: false
  property bool showStar: true
  property string subtitle: store.description(modelData)

  signal activated()
  signal hoveredByMouse()
  signal contextRequested(real x, real y)

  height: 40

  Rectangle {
    anchors.fill: parent
    radius: Theme.innerRadius
    color: row.current ? Theme.pressed : mouse.containsMouse ? Theme.hover : "transparent"
    Behavior on color { ColorAnimation { duration: 90 } }
  }

  AppIcon {
    id: icon
    x: 8
    anchors.verticalCenter: parent.verticalCenter
    size: 26
    entry: row.modelData
    source: row.store.iconSource(row.modelData)
  }

  Column {
    anchors.left: icon.right
    anchors.leftMargin: 10
    anchors.right: trailing.left
    anchors.rightMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    spacing: 1
    Text {
      width: parent.width
      elide: Text.ElideRight
      text: row.modelData?.name ?? ""
      color: Theme.text
      font.family: Theme.font
      font.pixelSize: Theme.fontSize
    }
    Text {
      visible: text !== ""
      width: parent.width
      elide: Text.ElideRight
      text: row.subtitle
      color: "#8a8575"
      font.family: Theme.font
      font.pixelSize: Theme.smallSize - 1
    }
  }

  Row {
    id: trailing
    anchors.right: parent.right
    anchors.rightMargin: 10
    anchors.verticalCenter: parent.verticalCenter
    spacing: 8
    Text {
      visible: row.showSection
      anchors.verticalCenter: parent.verticalCenter
      text: row.modelData ? row.store.sectionOf(row.modelData) : ""
      color: Theme.faint
      font.family: Theme.font
      font.pixelSize: Theme.smallSize - 1
    }
    Text {
      visible: row.modelData?.runInTerminal ?? false
      anchors.verticalCenter: parent.verticalCenter
      text: Theme.glyph(0xF018D)
      color: Theme.faint
      font.family: Theme.font
      font.pixelSize: Theme.iconSize
    }
    Text {
      visible: row.showStar && row.store.favorites.indexOf(row.modelData?.id) >= 0
      anchors.verticalCenter: parent.verticalCenter
      text: Theme.glyph(0xF04CE)
      color: Theme.accent
      font.family: Theme.font
      font.pixelSize: Theme.iconSize
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    // Only a real pointer move selects, so scrolling under a resting cursor
    // doesn't steal the keyboard selection.
    onPositionChanged: row.hoveredByMouse()
    onClicked: m => {
      if (m.button === Qt.RightButton) row.contextRequested(m.x, m.y)
      else if (m.button === Qt.MiddleButton) row.store.toggleFavorite(row.modelData.id)
      else row.activated()
    }
  }
}
