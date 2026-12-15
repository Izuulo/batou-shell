import QtQuick
import qs

// Right-click menu for an app, drawn inside the menu panel. Fill the panel
// with it; a click anywhere outside the box closes it.
Item {
  id: cm
  property var store
  property var entry: null
  property var items: []        // { icon, text, run } or { sep: true }
  property int current: -1
  property string viewCache: ""
  property bool searchingCache: false
  signal launched()

  visible: false
  z: 100

  function build(e, view, searching) {
    const s = store
    const fav = s.isFavorite(e.id)
    const hid = s.isHidden(e.id)
    const out = [{ icon: 0xF040A, text: "Launch", run: () => { s.launch(e); cm.launched() } }]
    for (const a of (e.actions ?? []))
      out.push({ icon: 0xF0142, text: a.name, run: () => { s.launch(e, a); cm.launched() } })
    out.push({ sep: true })
    out.push({ icon: fav ? 0xF04D2 : 0xF04CE, text: fav ? "Remove from favorites" : "Add to favorites",
               run: () => s.toggleFavorite(e.id) })
    if (view === "favorites" && !searching && fav) {
      const i = s.favorites.indexOf(e.id)
      if (i > 0) out.push({ icon: 0xF0143, text: "Move left", stay: true, run: () => s.moveFavorite(e.id, -1) })
      if (i < s.favorites.length - 1) out.push({ icon: 0xF0140, text: "Move right", stay: true, run: () => s.moveFavorite(e.id, 1) })
    }
    if (view === "recent" && !searching && s.launches[e.id])
      out.push({ icon: 0xF0156, text: "Remove from recent", run: () => s.forgetRecent(e.id) })
    out.push({ icon: hid ? 0xF0208 : 0xF0209, text: hid ? "Unhide" : "Hide from menu", run: () => s.toggleHidden(e.id) })
    out.push({ sep: true })
    out.push({ icon: 0xF0770, text: "Show desktop file", run: () => { s.showDesktopFile(e); cm.launched() } })
    out.push({ icon: 0xF03EB, text: "Edit desktop file", run: () => { s.editDesktopFile(e); cm.launched() } })
    return out
  }

  // (x, y) in this item's coordinates; keyboard opens it with current = 0.
  function openFor(e, view, searching, x, y, fromKeyboard) {
    entry = e
    viewCache = view
    searchingCache = searching
    items = build(e, view, searching)
    current = fromKeyboard ? 0 : -1
    box.x = Math.max(4, Math.min(x, width - box.width - 4))
    box.y = Math.max(4, Math.min(y, height - box.implicitHeight - 4))
    visible = true
  }
  function close() { visible = false }

  function step(d) {
    if (items.length === 0) return
    let i = current
    do { i = (i + d + items.length) % items.length } while (items[i].sep)
    current = i
  }
  function trigger(i) {
    const it = items[i]
    if (!it || it.sep) return
    const stay = it.stay === true
    it.run()
    if (stay && entry) { const c = current; items = build(entry, viewCache, searchingCache); current = Math.min(c, items.length - 1) }
    else close()
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    onPressed: cm.close()
    onWheel: w => w.accepted = true
  }

  Rectangle {
    id: box
    width: 240
    implicitHeight: col.implicitHeight + 2 * (4 + Theme.border)
    height: implicitHeight
    color: Theme.popupBg
    radius: Theme.radius
    border.width: Theme.border
    border.color: Theme.borderColor
    scale: cm.visible ? 1 : 0.96
    opacity: cm.visible ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 110 } }
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }   // swallow clicks on padding

    Column {
      id: col
      x: 4 + Theme.border
      y: 4 + Theme.border
      width: parent.width - 2 * x

      Repeater {
        model: cm.items
        delegate: Item {
          id: it
          required property var modelData
          required property int index
          width: col.width
          height: modelData.sep ? 9 : 26

          Rectangle {
            visible: it.modelData.sep === true
            anchors.verticalCenter: parent.verticalCenter
            x: 6
            width: parent.width - 12
            height: 1
            color: Theme.divider
          }
          Rectangle {
            visible: !it.modelData.sep
            anchors.fill: parent
            radius: Theme.innerRadius
            color: m.pressed ? Theme.pressed : cm.current === it.index ? Theme.hover : "transparent"
          }
          Text {
            id: ic
            visible: !it.modelData.sep
            x: 8
            width: 16
            anchors.verticalCenter: parent.verticalCenter
            text: it.modelData.icon ? Theme.glyph(it.modelData.icon) : ""
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: Theme.iconSize
          }
          Text {
            visible: !it.modelData.sep
            anchors.left: ic.right
            anchors.leftMargin: 8
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: it.modelData.text ?? ""
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
          }
          MouseArea {
            id: m
            anchors.fill: parent
            enabled: !it.modelData.sep
            hoverEnabled: true
            onPositionChanged: cm.current = it.index
            onClicked: cm.trigger(it.index)
          }
        }
      }
    }
  }
}
