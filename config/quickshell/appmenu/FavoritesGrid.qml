import QtQuick
import Quickshell
import qs

// Favourites as a Windows 11 "Pinned"-style grid. Tiles are positioned from
// `order` (desktop ids); while a tile is dragged `order` is rearranged live and
// the other tiles glide to their new slots. Dropping commits the order to
// AppData (appmenu.json); Esc (cancelDrag) restores it.
Item {
  id: grid
  required property AppData store

  readonly property int minTileWidth: 88
  readonly property int tileHeight: 84
  readonly property int iconSize: 40
  readonly property int animMs: 180

  readonly property var entries: store.favoriteEntries     // stable delegate order
  property var order: []                                     // live display order
  property int currentIndex: 0
  readonly property var currentEntry: store.byId[order[currentIndex]] ?? null
  readonly property int count: order.length

  readonly property int columns: Math.max(1, Math.floor(width / minTileWidth))
  readonly property real tileWidth: width / columns
  readonly property int rows: Math.ceil(count / columns)
  readonly property int visibleRows: Math.max(1, Math.floor(flick.height / tileHeight))
  readonly property real contentY: flick.contentY
  // The selection is only drawn once the keyboard is used (Win11 style);
  // the mouse shows plain hover instead.
  property bool keyboardActive: false

  // Drag state
  property string dragId: ""
  readonly property bool dragging: dragId !== ""
  property real dragX: 0          // dragged tile's top-left in content coordinates
  property real dragY: 0
  property real pointerY: 0       // pointer y in the viewport, for auto-scroll
  property bool releasing: false  // re-enables the settle animation on drop

  signal launchRequested(var entry)
  signal contextRequested(int index, real x, real y)   // x/y in grid coordinates
  signal hoverSelected()

  function syncOrder() { if (!dragging) order = entries.map(e => e.id) }
  onEntriesChanged: syncOrder()
  Component.onCompleted: syncOrder()
  onCountChanged: currentIndex = Math.max(0, Math.min(currentIndex, count - 1))

  function slotX(i) { return (i % columns) * tileWidth }
  function slotY(i) { return Math.floor(i / columns) * tileHeight }

  function reset() {
    cancelDrag()
    keyboardActive = false
    currentIndex = 0
    flick.contentY = 0
  }

  function ensureVisible(i) {
    const top = slotY(i), bottom = top + tileHeight
    if (top < flick.contentY) flick.contentY = top
    else if (bottom > flick.contentY + flick.height) flick.contentY = bottom - flick.height
  }

  function select(i) {
    if (count === 0) return
    keyboardActive = true
    currentIndex = Math.max(0, Math.min(count - 1, i))
    ensureVisible(currentIndex)
  }

  // 2D keyboard movement: dx = ±1 column, dy = ±1 row.
  function moveSelection(dx, dy) {
    if (count === 0) return
    let i = currentIndex + dx + dy * columns
    if (dy !== 0 && (i < 0 || i >= count)) return   // no wrapping off the top/bottom
    select(i)
  }

  function moveId(id, to) {
    const o = order.slice()
    const from = o.indexOf(id)
    if (from < 0 || to === from) return false
    o.splice(to, 0, o.splice(from, 1)[0])
    order = o
    return true
  }

  // Keyboard reorder of the selected tile (Alt/Ctrl+Shift + arrows).
  function moveCurrent(dx, dy) {
    if (count === 0 || dragging) return
    const to = currentIndex + dx + dy * columns
    if (to < 0 || to >= count) return
    if (moveId(order[currentIndex], to)) {
      store.setFavoriteOrder(order)
      select(to)
    }
  }

  // Pointer position (content coordinates) -> slot under it.
  function slotAt(cx, cy) {
    const col = Math.max(0, Math.min(columns - 1, Math.floor(cx / tileWidth)))
    const row = Math.max(0, Math.floor(cy / tileHeight))
    return Math.min(count - 1, row * columns + col)
  }

  function beginDrag(id) {
    dragId = id
    currentIndex = order.indexOf(id)
  }
  function updateDrag(x, y) {
    dragX = x
    dragY = y
    const to = slotAt(x + tileWidth / 2, y + tileHeight / 2)
    if (moveId(dragId, to)) currentIndex = to
  }
  function endDrag(commit) {
    if (!dragging) return
    releasing = true
    if (commit) store.setFavoriteOrder(order)
    const id = dragId
    dragId = ""
    if (!commit) order = entries.map(e => e.id)
    currentIndex = Math.max(0, order.indexOf(id))
    releasing = false
  }
  function cancelDrag() { endDrag(false) }

  Flickable {
    id: flick
    anchors.fill: parent
    clip: true
    interactive: false                 // the mouse is for dragging tiles
    contentWidth: width
    contentHeight: Math.max(height, grid.rows * grid.tileHeight)
    Behavior on contentY { enabled: !grid.dragging; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    // Wheel scrolling (Flickable doesn't take the wheel when not interactive).
    MouseArea {
      width: flick.contentWidth
      height: flick.contentHeight
      acceptedButtons: Qt.NoButton
      onWheel: w => {
        const max = Math.max(0, flick.contentHeight - flick.height)
        flick.contentY = Math.max(0, Math.min(max, flick.contentY - w.angleDelta.y / 120 * grid.tileHeight * 0.6))
      }
    }

    Repeater {
      model: ScriptModel { values: grid.entries }

      delegate: Item {
        id: tile
        required property var modelData
        readonly property string appId: modelData.id
        readonly property int slot: grid.order.indexOf(appId)
        readonly property bool dragged: grid.dragId === appId
        readonly property bool current: grid.currentIndex === slot

        width: grid.tileWidth
        height: grid.tileHeight
        x: dragged ? grid.dragX : grid.slotX(slot)
        y: dragged ? grid.dragY : grid.slotY(slot)
        z: dragged ? 10 : 0

        Behavior on x { enabled: !tile.dragged || grid.releasing; NumberAnimation { duration: grid.animMs; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: !tile.dragged || grid.releasing; NumberAnimation { duration: grid.animMs; easing.type: Easing.OutCubic } }

        Rectangle {
          id: face
          anchors.fill: parent
          anchors.margins: 2
          radius: Theme.innerRadius
          scale: tile.dragged ? 1.06 : (mouse.pressed ? 0.97 : 1)
          color: tile.dragged ? Theme.pressed
               : (tile.current && grid.keyboardActive) ? Theme.pressed
               : mouse.containsMouse ? Theme.hover
               : "transparent"
          border.width: tile.dragged ? 1 : 0
          border.color: Theme.borderColor
          Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
          Behavior on color { ColorAnimation { duration: 90 } }

          AppIcon {
            id: icon
            anchors.horizontalCenter: parent.horizontalCenter
            y: 12
            size: grid.iconSize
            entry: tile.modelData
            source: grid.store.iconSource(tile.modelData)
          }

          Text {
            anchors.top: icon.bottom
            anchors.topMargin: 6
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 10
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: tile.modelData.name
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.smallSize
          }
        }

        MouseArea {
          id: mouse
          anchors.fill: parent
          hoverEnabled: true
          preventStealing: true
          acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
          property point pressAt
          property point grabOffset
          property bool armed: false

          onPressed: m => {
            pressAt = Qt.point(m.x, m.y)
            grabOffset = Qt.point(m.x, m.y)
            armed = m.button === Qt.LeftButton
          }
          onPositionChanged: m => {
            if (!pressed) {
              if (!grid.dragging) { grid.keyboardActive = false; grid.currentIndex = tile.slot; grid.hoverSelected() }
              return
            }
            if (!armed) return
            const p = mapToItem(flick.contentItem, m.x, m.y)
            if (!grid.dragging) {
              if (Math.abs(m.x - pressAt.x) + Math.abs(m.y - pressAt.y) < 6) return
              grid.beginDrag(tile.appId)
            }
            if (grid.dragId !== tile.appId) return   // cancelled with Esc
            grid.pointerY = mapToItem(flick, m.x, m.y).y
            grid.updateDrag(p.x - grabOffset.x, p.y - grabOffset.y)
          }
          onReleased: m => {
            if (grid.dragId === tile.appId) { grid.endDrag(true); armed = false }
          }
          onCanceled: if (grid.dragId === tile.appId) grid.cancelDrag()
          onClicked: m => {
            if (!armed && m.button === Qt.LeftButton) return   // was a drag
            armed = false
            if (m.button === Qt.RightButton) {
              const p = mapToItem(grid, m.x, m.y)
              grid.contextRequested(tile.slot, p.x, p.y)
            } else if (m.button === Qt.MiddleButton) {
              grid.store.toggleFavorite(tile.appId)
            } else {
              grid.launchRequested(tile.modelData)
            }
          }
        }
      }
    }
  }

  // Scroll while dragging near the top/bottom edge.
  Timer {
    interval: 16
    repeat: true
    running: grid.dragging && flick.contentHeight > flick.height
             && (grid.pointerY < 28 || grid.pointerY > flick.height - 28)
    onTriggered: {
      const max = flick.contentHeight - flick.height
      const d = grid.pointerY < 28 ? -8 : 8
      const before = flick.contentY
      flick.contentY = Math.max(0, Math.min(max, flick.contentY + d))
      grid.updateDrag(grid.dragX, grid.dragY + (flick.contentY - before))
    }
  }

  // Scroll indicator
  Rectangle {
    visible: flick.contentHeight > flick.height
    anchors.right: parent.right
    width: 3
    radius: 1.5
    color: "#4d9a9488"
    y: flick.visibleArea.yPosition * flick.height
    height: Math.max(20, flick.visibleArea.heightRatio * flick.height)
  }
}
