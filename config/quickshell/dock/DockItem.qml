import QtQuick
import qs
import qs.appmenu

// One dock slot: icon (magnified by the dock's layout), active highlight,
// running dots, launch bounce. Input is handled by the dock's MouseArea.
Item {
  id: item
  property var dock
  property string key
  readonly property bool isSep: dock.isSep(key)
  readonly property bool isLauncher: key === dock.launcherKey
  readonly property var app: isSep ? null : DockService.appByKey[key] || null
  readonly property bool hovered: dock.hoveredKey === key
  readonly property bool isDragged: dock.dragging && dock.dragKey === key
  readonly property int winCount: isLauncher ? (AppMenuState.isOpen ? 1 : 0) : app ? app.windows.length : 0
  readonly property bool isActive: isLauncher ? AppMenuState.isOpen : !!(app && app.active)
  readonly property bool pressed: dock.pressedKey === key

  x: isDragged ? dock.pointerX - dock.grabOffset : (dock.layout.x[key] || 0)
  width: dock.layout.w[key] || dock.slotW
  height: dock.slotH
  z: isDragged ? 10 : hovered ? 5 : 0

  Behavior on x { enabled: dock.animateLayout && !item.isDragged; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
  Behavior on width { enabled: dock.animateLayout; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

  // Pop in when an app appears after startup.
  property real appear: 1
  Component.onCompleted: if (dock.ready) { appear = 0; appearAnim.start() }
  NumberAnimation { id: appearAnim; target: item; property: "appear"; to: 1; duration: 320; easing.type: Easing.OutBack }
  opacity: appear < 0 ? 0 : Math.min(1, appear * 1.5)

  // Separator between pinned and running-only apps.
  Rectangle {
    visible: item.isSep
    width: 1
    height: dock.iconSize - 6
    anchors.horizontalCenter: parent.horizontalCenter
    y: dock.slotH - dock.iconBottom - dock.iconSize + 3
    color: Theme.divider
  }

  Item {
    id: iconBox
    visible: !item.isSep
    width: dock.iconSize
    height: dock.iconSize
    anchors.horizontalCenter: parent.horizontalCenter
    y: dock.slotH - dock.iconBottom - dock.iconSize
    transform: Translate { y: item.bounceY }
    // Hover swell and press dip are pure transforms around the icon's bottom
    // centre: nothing else moves.
    property real hoverScale: item.hovered ? dock.hoverScale : 1
    property real pressScale: item.pressed ? 0.9 : 1
    Behavior on hoverScale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Behavior on pressScale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    scale: item.appear * hoverScale * pressScale
    transformOrigin: Item.Bottom

    // App menu launcher: the Nerd Font "apps" grid, scaled with the dock.
    Text {
      visible: item.isLauncher
      anchors.centerIn: parent
      text: Theme.glyph(0xF003B)
      color: AppMenuState.isOpen ? Theme.bone : Theme.text
      font.family: Theme.font
      font.pixelSize: Math.round(dock.iconSize * 0.76)
      Behavior on color { ColorAnimation { duration: 160 } }
    }

    Image {
      visible: !item.isLauncher
      anchors.fill: parent
      source: item.app ? DockService.iconFor(item.app) : ""
      sourceSize.width: Math.ceil(dock.iconSize * dock.hoverScale)
      sourceSize.height: Math.ceil(dock.iconSize * dock.hoverScale)
      fillMode: Image.PreserveAspectFit
      smooth: true
      mipmap: true
      asynchronous: true
      opacity: item.isDragged ? 0.85 : 1
    }
  }

  // Running indicators: one dot per window, up to three.
  Row {
    visible: !item.isSep
    anchors.horizontalCenter: parent.horizontalCenter
    y: dock.slotH - 4
    spacing: 3
    Repeater {
      model: Math.min(3, item.winCount)
      Rectangle {
        required property int index
        // The focused app's first dot stretches into a short pill.
        width: index === 0 && item.isActive ? 12 : 4
        height: 4
        radius: 2
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        color: item.app && item.app.urgent ? Theme.urgent
             : item.isActive ? Theme.text : Theme.accent
        Behavior on color { ColorAnimation { duration: 160 } }
      }
    }
  }

  // Launch bounce, until a new window shows up (max ~6 s).
  property real bounceY: 0
  property bool bouncing: false
  property int launchCount: 0
  onWinCountChanged: if (bouncing && winCount > launchCount) bouncing = false
  Timer { id: bounceTimeout; interval: 6000; onTriggered: item.bouncing = false }
  Connections {
    target: DockService
    function onLaunched(k) {
      if (k !== item.key) return
      item.launchCount = item.winCount
      item.bouncing = true
      bounceTimeout.restart()
    }
  }
  SequentialAnimation {
    running: item.bouncing
    loops: Animation.Infinite
    alwaysRunToEnd: true
    NumberAnimation { target: item; property: "bounceY"; to: -16; duration: 260; easing.type: Easing.OutQuad }
    NumberAnimation { target: item; property: "bounceY"; to: 0; duration: 260; easing.type: Easing.InQuad }
    PauseAnimation { duration: 60 }
  }
}
