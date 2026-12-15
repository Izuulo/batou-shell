import QtQuick
import Quickshell

// A popup under a bar item, styled like the hypr-dock menu. Closes on an
// outside click (grabFocus). Put a single layout inside it.
PopupWindow {
  id: pop
  property Item target
  property int padding: 8
  // "center" under the target, or "right": flush with the bar's right end.
  property string align: "center"
  default property alias content: body.data
  property real closedAt: 0

  color: "transparent"
  grabFocus: true
  implicitWidth: body.childrenRect.width + 2 * (padding + Theme.border)
  implicitHeight: body.childrenRect.height + 2 * (padding + Theme.border)
  anchor.adjustment: PopupAdjustment.Slide

  function open() {
    const win = target.QsWindow.window
    const p = target.mapToItem(win.contentItem, target.width / 2, 0)
    anchor.window = win
    anchor.rect.x = align === "right" ? win.width - implicitWidth : Math.round(p.x - implicitWidth / 2)
    // gaps_out below the bar: popups start where tiled windows' frames do.
    anchor.rect.y = win.height + Theme.gap
    anchor.rect.width = 1
    anchor.rect.height = 1
    visible = true
  }

  // The outside click that closes the popup may also land on its own bar
  // button; don't let that click reopen it straight away.
  function toggle() {
    if (visible) visible = false
    else if (Date.now() - closedAt > 300) open()
  }

  onVisibleChanged: if (!visible) closedAt = Date.now()

  Rectangle {
    anchors.fill: parent
    color: Theme.popupBg
    radius: Theme.radius
    border.width: Theme.border
    border.color: Theme.borderColor

    Item {
      id: body
      x: pop.padding + Theme.border
      y: pop.padding + Theme.border
      width: childrenRect.width
      height: childrenRect.height
    }
  }
}
