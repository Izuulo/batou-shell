import QtQuick
import Quickshell
import qs

// Right-click menu for a dock icon, styled like the bar's Dropdown (popupBg,
// 2px border, Theme.radius). Opens above the icon; closes on an outside click.
PopupWindow {
  id: pop
  property var dock
  property string key: ""
  readonly property var app: key ? DockService.appByKey[key] || null : null
  readonly property var entry: app ? app.entry : null
  readonly property int padding: 6
  property real closedAt: 0

  color: "transparent"
  grabFocus: !dock.testMode
  implicitWidth: body.implicitWidth + 2 * (padding + Theme.border)
  implicitHeight: body.implicitHeight + 2 * (padding + Theme.border)
  anchor.adjustment: PopupAdjustment.Slide
  anchor.edges: Edges.Top
  anchor.gravity: Edges.Top

  onVisibleChanged: if (!visible) closedAt = Date.now()
  onAppChanged: if (visible && !app) visible = false

  function openFor(k) {
    if (visible || Date.now() - closedAt < 250) { visible = false; return }
    key = k
    const L = dock.layout
    const s = dock.hoverScale
    anchor.window = dock
    anchor.rect.x = Math.round(L.x[k] + L.w[k] / 2)
    anchor.rect.y = Math.round(dock.height - Theme.gap - dock.bgH + dock.padTop + dock.slotH
                               - dock.iconBottom - dock.iconSize * s - 8)
    anchor.rect.width = 1
    anchor.rect.height = 1
    visible = true
  }

  function run(f) { visible = false; f() }

  Rectangle {
    anchors.fill: parent
    color: Theme.popupBg
    radius: Theme.radius
    border.width: Theme.border
    border.color: Theme.borderColor

    Column {
      id: body
      x: pop.padding + Theme.border
      y: pop.padding + Theme.border
      spacing: 0

      // Header: app name
      Item {
        width: Theme.menuWidth
        height: 24
        Text {
          x: 8
          width: parent.width - 16
          anchors.verticalCenter: parent.verticalCenter
          text: pop.app ? pop.app.name : ""
          elide: Text.ElideRight
          color: Theme.textDim
          font.family: Theme.font
          font.pixelSize: Theme.smallSize
        }
      }

      // Open windows (most recent first)
      Repeater {
        model: pop.app ? pop.app.windows : []
        MenuItem {
          required property var modelData
          icon: modelData.activated ? "●" : "○"
          text: modelData.title || pop.app.name
          trailing: modelData.workspace ? (modelData.workspace.id > 0 ? String(modelData.workspace.id) : modelData.workspace.name.replace("special:", "")) : ""
          onTriggered: pop.run(() => DockService.focusWindow(modelData))
        }
      }

      MenuSep { visible: pop.app && pop.app.windows.length > 0 }

      // Desktop actions (New Private Window, ...)
      Repeater {
        model: pop.entry ? pop.entry.actions : []
        MenuItem {
          required property var modelData
          icon: Theme.glyph(0xF0415)
          text: modelData.name
          onTriggered: pop.run(() => { modelData.execute(); DockService.launched(pop.key) })
        }
      }

      MenuItem {
        icon: Theme.glyph(0xF0415)
        text: pop.app && pop.app.windows.length > 0 ? "New window" : "Open"
        onTriggered: { const a = pop.app; pop.run(() => DockService.launch(a)) }
      }

      MenuItem {
        icon: pop.app && pop.app.pinned ? Theme.glyph(0xF0931) : Theme.glyph(0xF0403)
        text: pop.app && pop.app.pinned ? "Unpin from dock" : "Pin to dock"
        onTriggered: { const a = pop.app; pop.run(() => DockService.togglePin(a)) }
      }

      MenuSep { visible: pop.app && pop.app.windows.length > 0 }

      MenuItem {
        visible: pop.app && pop.app.windows.length > 0
        icon: Theme.glyph(0xF0156)
        text: pop.app && pop.app.windows.length > 1 ? "Close all " + pop.app.windows.length + " windows" : "Close window"
        onTriggered: { const a = pop.app; pop.run(() => DockService.closeAll(a)) }
      }
    }
  }

  component MenuSep: Item {
    width: Theme.menuWidth
    height: visible ? 9 : 0
    Rectangle {
      anchors.centerIn: parent
      width: parent.width - 12
      height: 1
      color: Theme.divider
    }
  }
}
