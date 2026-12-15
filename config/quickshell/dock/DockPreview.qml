import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import qs

// Windows 11-style window previews above a dock icon: one card per window
// (title, live thumbnail, × on hover). A separate popup surface, so the dock's
// own surface stays small; it only exists while shown.
//
// Opened by DockWindow (hover 300 ms, or click on a multi-window app). A
// click-opened ("sticky") preview also takes a Hyprland focus grab, so Esc
// and outside clicks close it.
PopupWindow {
  id: pop
  property var dock
  property string key: ""
  property bool want: false
  property bool sticky: false
  readonly property var app: key ? DockService.appByKey[key] || null : null
  readonly property int count: app ? app.windows.length : 0
  readonly property bool hovered: hover.hovered

  readonly property int thumbW: 240
  readonly property int thumbH: 150
  readonly property int pad: 6

  function show(k, isSticky) {
    key = k
    sticky = isSticky
    want = true
  }
  function hide() { want = false; sticky = false }

  onCountChanged: if (want && count === 0) hide()

  // Fade + slide up; the surface stays mapped until the fade-out ends.
  property real shownAmt: want ? 1 : 0
  Behavior on shownAmt { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
  visible: (want || shownAmt > 0.01) && app !== null

  color: "transparent"
  implicitWidth: frame.width
  implicitHeight: frame.height
  onImplicitWidthChanged: if (visible) anchor.updateAnchor()

  anchor.window: dock
  anchor.rect.x: key && dock.layout.x[key] !== undefined ? Math.round(dock.layout.x[key] + dock.layout.w[key] / 2) : 0
  anchor.rect.y: Math.round(dock.height - Theme.gap - dock.bgH + dock.padTop + dock.slotH
                            - dock.iconBottom - dock.iconSize * dock.hoverScale - 8)
  anchor.rect.width: 1
  anchor.rect.height: 1
  anchor.edges: Edges.Top
  anchor.gravity: Edges.Top
  anchor.adjustment: PopupAdjustment.Slide

  HyprlandFocusGrab {
    active: pop.visible && pop.want && pop.sticky && !pop.dock.testMode
    windows: [pop, pop.dock]
    onCleared: pop.hide()
  }

  Rectangle {
    id: frame
    width: row.implicitWidth + 2 * (pop.pad + Theme.border)
    height: row.implicitHeight + 2 * (pop.pad + Theme.border)
    color: Theme.popupBg
    radius: Theme.radius
    border.width: Theme.border
    border.color: Theme.borderColor
    opacity: pop.shownAmt
    transform: Translate { y: Math.round((1 - pop.shownAmt) * 10) }

    focus: true
    Keys.onEscapePressed: pop.hide()
    HoverHandler { id: hover }

    Row {
      id: row
      x: pop.pad + Theme.border
      y: pop.pad + Theme.border
      spacing: 4
      Repeater {
        model: pop.app ? pop.app.windows : []
        delegate: Card {}
      }
    }
  }

  component Card: Rectangle {
    id: card
    required property var modelData
    readonly property var tl: modelData
    readonly property var wsize: tl.lastIpcObject && tl.lastIpcObject.size ? tl.lastIpcObject.size : [16, 10]
    readonly property real aspect: wsize[0] / Math.max(1, wsize[1])
    readonly property int tw: Math.round(Math.min(pop.thumbW, pop.thumbH * aspect))
    readonly property int th: Math.round(Math.min(pop.thumbH, pop.thumbW / aspect))
    readonly property bool isActive: tl === Hyprland.activeToplevel

    width: Math.max(tw, 140) + 12
    height: 26 + th + 6
    radius: Theme.innerRadius
    color: cardHover.hovered ? Theme.hover : isActive ? "#149a9488" : "transparent"
    Behavior on color { ColorAnimation { duration: 100 } }

    HoverHandler { id: cardHover }
    TapHandler {
      onTapped: { DockService.focusWindow(card.tl); pop.hide() }
    }

    // Header: app icon, title, × (on hover)
    Image {
      id: hIcon
      x: 6
      y: 5
      width: 16
      height: 16
      sourceSize: Qt.size(32, 32)
      source: pop.app ? DockService.iconFor(pop.app) : ""
      smooth: true
      asynchronous: true
    }
    Text {
      anchors.left: hIcon.right
      anchors.leftMargin: 6
      anchors.right: closeBtn.left
      anchors.rightMargin: 4
      anchors.verticalCenter: hIcon.verticalCenter
      text: card.tl.title || (pop.app ? pop.app.name : "")
      elide: Text.ElideRight
      color: Theme.text
      font.family: Theme.font
      font.pixelSize: Theme.smallSize
    }
    Rectangle {
      id: closeBtn
      x: card.width - width - 4
      y: 3
      width: 20
      height: 20
      radius: Theme.innerRadius
      opacity: cardHover.hovered ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: 100 } }
      color: closeMouse.pressed ? "#40e19e74" : closeMouse.containsMouse ? "#26e19e74" : "transparent"
      Text {
        anchors.centerIn: parent
        text: Theme.glyph(0xF0156)
        color: closeMouse.containsMouse ? Theme.urgent : Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.iconSize
      }
      MouseArea {
        id: closeMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: cardHover.hovered
        onClicked: DockService.closeWindow(card.tl)
      }
    }

    // Thumbnail: live capture of the window while the preview is visible,
    // the app icon until (or if) a frame arrives.
    ClippingRectangle {
      x: Math.round((card.width - width) / 2)
      y: 26
      width: card.tw
      height: card.th
      radius: Theme.innerRadius
      color: "#121212"

      ScreencopyView {
        id: view
        anchors.fill: parent
        captureSource: pop.visible && card.tl.wayland ? card.tl.wayland : null
        live: pop.visible
        constraintSize: Qt.size(card.tw, card.th)
      }
      Image {
        visible: !view.hasContent
        anchors.centerIn: parent
        width: 48
        height: 48
        sourceSize: Qt.size(48, 48)
        source: pop.app ? DockService.iconFor(pop.app) : ""
        asynchronous: true
      }
    }
  }
}
