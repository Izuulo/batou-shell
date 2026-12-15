import QtQuick

// Mute toggle + slider for one Pipewire node (volume mixer).
Item {
  id: vr
  property var node
  property string onGlyph: ""
  property string offGlyph: ""
  readonly property bool ok: node !== null && node !== undefined && node.audio !== null
  readonly property bool isMuted: ok ? node.audio.muted : true
  width: Theme.menuWidth
  height: 22
  Rectangle {
    id: muteBtn
    x: 4
    width: 20; height: 20
    anchors.verticalCenter: parent.verticalCenter
    radius: Theme.innerRadius
    color: mm.pressed ? Theme.pressed : mm.containsMouse ? Theme.hover : "transparent"
    Text {
      anchors.centerIn: parent
      text: vr.isMuted ? vr.offGlyph : vr.onGlyph
      color: vr.isMuted ? Theme.faint : Theme.text
      font.family: Theme.font
      font.pixelSize: Theme.iconSize
    }
    MouseArea {
      id: mm
      anchors.fill: parent
      hoverEnabled: true
      onClicked: if (vr.ok) vr.node.audio.muted = !vr.node.audio.muted
    }
  }
  Slider {
    anchors.left: muteBtn.right
    anchors.leftMargin: 6
    anchors.right: parent.right
    anchors.rightMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    value: vr.ok ? vr.node.audio.volume : 0
    opacity: vr.isMuted ? 0.5 : 1
    onMoved: v => { if (vr.ok) { vr.node.audio.muted = false; vr.node.audio.volume = Math.max(0, Math.min(1, v)) } }
  }
}
