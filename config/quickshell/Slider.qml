import QtQuick

// Flat, square slider in the swayosd colours (bone on faint).
Item {
  id: root
  property real value: 0          // 0..1
  signal moved(real value)

  implicitWidth: Theme.menuWidth - 16
  implicitHeight: 20

  Rectangle {
    anchors.verticalCenter: parent.verticalCenter
    width: parent.width
    height: 4
    radius: 2
    color: Theme.faint
    Rectangle {
      width: parent.width * Math.max(0, Math.min(1, root.value))
      height: parent.height
      radius: 2
      color: Theme.bone
    }
  }
  Rectangle {
    anchors.verticalCenter: parent.verticalCenter
    x: (parent.width - width) * Math.max(0, Math.min(1, root.value))
    width: 4
    height: 14
    radius: 2
    color: Theme.text
  }

  MouseArea {
    anchors.fill: parent
    function set(mx) { root.moved(Math.max(0, Math.min(1, mx / width))) }
    onPressed: m => set(m.x)
    onPositionChanged: m => { if (pressed) set(m.x) }
    onWheel: w => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
  }
}
