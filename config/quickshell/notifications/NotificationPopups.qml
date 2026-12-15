import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// Popups, always on the first (leftmost) monitor, top right. The cards line up with a tiled window's
// outer frame there: 6px (gaps_out) below the bar's reserved area and from
// the right screen edge, 6px apart (2 × gaps_in, like two tiled windows).
PanelWindow {
  id: win
  readonly property int cardWidth: 380

  screen: Array.from(Quickshell.screens).sort((a, b) => a.x - b.x || a.y - b.y)[0]
  anchors { top: true; right: true }
  margins.top: Theme.gap
  // The 6px gap to the screen edge is inside the window, so cards can slide
  // in from the edge; the input mask keeps that strip click-through.
  implicitWidth: cardWidth + Theme.gap
  implicitHeight: Math.max(1, list.contentHeight + 240)
  exclusiveZone: 0
  color: "transparent"
  mask: Region { item: list }

  WlrLayershell.namespace: "quickshell-notifications"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand   // inline replies

  ListView {
    id: list
    width: win.cardWidth
    height: contentHeight
    interactive: false
    spacing: 6
    model: NotifService.popups

    delegate: NotificationCard {
      required property int nid
      notif: NotifService.find(nid)
      timeout: NotifService.timeoutFor(notif)
      onExpired: NotifService.expirePopup(nid)
    }

    add: Transition {
      ParallelAnimation {
        NumberAnimation { property: "x"; from: win.cardWidth; to: 0; duration: 280; easing.type: Easing.OutCubic }
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
      }
    }
    remove: Transition {
      ParallelAnimation {
        NumberAnimation { property: "x"; to: win.cardWidth; duration: 220; easing.type: Easing.InCubic }
        NumberAnimation { property: "opacity"; to: 0; duration: 200; easing.type: Easing.InCubic }
      }
    }
    displaced: Transition {
      NumberAnimation { properties: "x,y"; duration: 240; easing.type: Easing.OutCubic }
      NumberAnimation { property: "opacity"; to: 1; duration: 120 }
    }
  }
}
