import QtQuick
import Quickshell
import Quickshell.Widgets
import qs

// One result row: 20px icon (theme icon or Nerd Font glyph), title, dim
// subtitle, trailing hint. Same look as wofi's #entry.
Item {
  id: row
  required property var modelData
  required property int index
  property bool selected: false
  readonly property var item: modelData
  property bool confirming: false

  signal activated(int index)
  signal actionsRequested(int index)
  signal hoveredIndex(int index)

  implicitHeight: RunnerStyle.rowHeight
  width: ListView.view ? ListView.view.width : implicitWidth

  readonly property string iconSource: {
    const n = item.icon || ""
    if (!n) return ""
    if (n.startsWith("/")) return "file://" + n
    if (n.startsWith("file:") || n.startsWith("image:")) return n
    return Quickshell.iconPath(n, true)
  }
  readonly property color fg: confirming ? Theme.urgent
                            : selected ? RunnerStyle.textSelected : Theme.text

  Rectangle {
    anchors.fill: parent
    radius: Theme.innerRadius
    color: row.selected ? RunnerStyle.selected
         : mouse.containsMouse ? RunnerStyle.hover : "transparent"
  }

  Item {
    id: iconBox
    x: RunnerStyle.rowPadding
    anchors.verticalCenter: parent.verticalCenter
    width: RunnerStyle.iconSize
    height: RunnerStyle.iconSize

    IconImage {
      id: img
      anchors.fill: parent
      visible: row.iconSource !== "" && status !== Image.Error
      source: row.iconSource
      asynchronous: true
    }
    Text {
      anchors.centerIn: parent
      visible: row.iconSource === "" || img.status === Image.Error
      text: row.item.glyph || Theme.glyph(0xF003B)   // 󰀻 generic app
      color: row.confirming ? Theme.urgent : Theme.accent
      font.family: Theme.font
      font.pixelSize: 16
    }
  }

  Row {
    anchors.left: iconBox.right
    anchors.leftMargin: RunnerStyle.iconGap
    anchors.right: trail.left
    anchors.rightMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    spacing: 8
    clip: true

    Text {
      id: title
      width: Math.min(implicitWidth, parent.width)
      elide: Text.ElideRight
      text: row.item.title || ""
      color: row.fg
      font.family: Theme.font
      font.pixelSize: RunnerStyle.fontSize
      textFormat: Text.PlainText
    }
    Text {
      anchors.baseline: title.baseline
      width: Math.max(0, parent.width - title.width - parent.spacing)
      visible: text !== "" && width > 20
      elide: Text.ElideRight
      text: row.item.subtitle || ""
      color: RunnerStyle.dim
      font.family: Theme.font
      font.pixelSize: RunnerStyle.smallSize
      textFormat: Text.PlainText
    }
  }

  Text {
    id: trail
    z: 1
    anchors.right: parent.right
    anchors.rightMargin: RunnerStyle.rowPadding
    anchors.verticalCenter: parent.verticalCenter
    text: row.confirming ? "↵ again to confirm"
        : row.item.hasActions ? Theme.glyph(0xF0142)          // 󰅂 chevron-right
        : (row.item.trailing || "")
    color: row.confirming ? Theme.urgent : RunnerStyle.dim
    font.family: Theme.font
    font.pixelSize: row.item.hasActions && !row.confirming ? 14 : RunnerStyle.smallSize

    MouseArea {
      // Clicking the chevron opens the entry's actions.
      anchors.fill: parent
      anchors.margins: -6
      enabled: row.item.hasActions === true
      cursorShape: Qt.PointingHandCursor
      onClicked: row.actionsRequested(row.index)
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: m => {
      if (m.button === Qt.RightButton && row.item.hasActions) row.actionsRequested(row.index)
      else row.activated(row.index)
    }
  }
}
