import QtQuick

// A bar slot: optional glyph + optional label, dock-style square hover.
Item {
  id: root
  property string icon: ""
  property string text: ""
  property color color: Theme.text
  property int iconSize: Theme.iconSize
  property int fontSize: Theme.fontSize
  property int padding: Theme.buttonPadding
  property int minWidth: Theme.iconSlot
  property int maxTextWidth: 0      // > 0 elides the label
  property bool interactive: true
  property bool scrollable: false   // false lets the wheel through to the parent
  property bool active: false       // keep the hover look, e.g. while a popup is open
  readonly property alias hovered: mouse.containsMouse

  signal clicked(int button)
  signal scrolled(int step)         // +1 up, -1 down

  implicitHeight: Theme.contentHeight
  implicitWidth: Math.max(minWidth, row.implicitWidth + 2 * padding)

  Behavior on opacity { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

  Rectangle {
    anchors.fill: parent
    anchors.margins: 2
    radius: Theme.innerRadius
    color: !root.interactive ? "transparent"
         : mouse.pressed ? Theme.pressed
         : (mouse.containsMouse || root.active) ? Theme.hover : "transparent"
    Behavior on color { ColorAnimation { duration: 120 } }
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: 6
    Text {
      visible: root.icon !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: root.icon
      color: root.color
      font.family: Theme.font
      font.pixelSize: root.iconSize
    }
    Text {
      visible: root.text !== ""
      anchors.verticalCenter: parent.verticalCenter
      width: root.maxTextWidth > 0 ? Math.min(implicitWidth, root.maxTextWidth) : implicitWidth
      elide: Text.ElideRight
      text: root.text
      color: root.color
      font.family: Theme.font
      font.pixelSize: root.fontSize
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    enabled: root.interactive
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: m => root.clicked(m.button)
    property int acc: 0
    onWheel: w => {
      if (!root.scrollable) { w.accepted = false; return }
      acc += w.angleDelta.y
      while (acc >= 120) { acc -= 120; root.scrolled(1) }
      while (acc <= -120) { acc += 120; root.scrolled(-1) }
    }
  }
}
