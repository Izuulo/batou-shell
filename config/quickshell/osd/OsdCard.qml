import QtQuick
import qs

// The OSD surface: Batou popup look (popupBg, 4px radius, 2px border) with
// the swayosd layout (glyph, bone-on-faint bar, value).
// kind: "progress" | "text" | "media"
Rectangle {
  id: card
  property string kind: "text"
  property string icon: ""
  property string title: ""     // small dim line (device name, artist, ...)
  property string text: ""      // main line, or the value next to the bar
  property real value: 0        // 0..1 for "progress"
  property bool dim: false      // muted / off
  property string art: ""       // media cover url

  // Local geometry (Theme has no OSD values).
  readonly property int pad: 12
  readonly property int iconBox: 24
  readonly property int glyphSize: 18
  readonly property int barWidth: 200
  readonly property int maxTextWidth: 420
  readonly property int artSize: 44

  color: Theme.popupBg
  radius: Theme.radius
  border.width: Theme.border
  border.color: Theme.borderColor

  implicitWidth: row.implicitWidth + 2 * (pad + Theme.border)
  implicitHeight: Math.max(44, row.implicitHeight + 2 * (8 + Theme.border))
  width: implicitWidth
  height: implicitHeight

  Row {
    id: row
    anchors.centerIn: parent
    spacing: 10

    // Glyph (progress / text) or cover art (media).
    Item {
      width: card.kind === "media" ? card.artSize : card.iconBox
      height: card.kind === "media" ? card.artSize : card.iconBox
      anchors.verticalCenter: parent.verticalCenter

      Text {
        anchors.centerIn: parent
        visible: card.kind !== "media" || cover.status !== Image.Ready
        text: card.icon
        color: card.dim ? Theme.faint : Theme.text
        font.family: Theme.font
        font.pixelSize: card.kind === "media" ? 26 : card.glyphSize
      }
      Image {
        id: cover
        anchors.fill: parent
        visible: card.kind === "media" && status === Image.Ready
        source: card.kind === "media" ? card.art : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: card.artSize * 2
        sourceSize.height: card.artSize * 2
      }
    }

    // progress: [title] + bar
    Column {
      visible: card.kind === "progress"
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0
      Text {
        visible: card.title !== ""
        width: card.barWidth
        text: card.title
        elide: Text.ElideRight
        color: Theme.textDim
        font.family: Theme.font
        font.pixelSize: Theme.smallSize
      }
      Slider {
        width: card.barWidth
        value: card.value
        opacity: card.dim ? 0.45 : 1
      }
    }
    Text {
      visible: card.kind === "progress"
      anchors.verticalCenter: parent.verticalCenter
      width: 40
      horizontalAlignment: Text.AlignRight
      text: card.text
      color: card.dim ? Theme.textDim : Theme.text
      font.family: Theme.font
      font.pixelSize: Theme.fontSize
    }

    // text / media: main line + optional secondary line
    Column {
      visible: card.kind !== "progress"
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2
      Text {
        id: mainText
        width: Math.min(implicitWidth, card.maxTextWidth)
        text: card.text
        elide: Text.ElideRight
        color: card.dim ? Theme.textDim : Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
      }
      Text {
        visible: card.title !== ""
        width: Math.min(implicitWidth, card.maxTextWidth)
        text: card.title
        elide: Text.ElideRight
        color: Theme.textDim
        font.family: Theme.font
        font.pixelSize: Theme.smallSize
      }
    }
  }
}
