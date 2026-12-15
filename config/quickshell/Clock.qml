import QtQuick
import Quickshell

// "Tuesday 19:54". Left click: calendar.
// Right click: switch to "15 December W51 2026" and back.
BarButton {
  id: root
  property bool alt: false
  readonly property string format: alt ? "d MMMM 'W'ww yyyy" : "dddd HH:mm"

  SystemClock { id: clock; precision: SystemClock.Minutes }

  // Qt has no ISO week token: substitute it before formatting.
  function isoWeek(d) {
    const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()))
    const day = t.getUTCDay() || 7
    t.setUTCDate(t.getUTCDate() + 4 - day)
    const y0 = new Date(Date.UTC(t.getUTCFullYear(), 0, 1))
    return Math.ceil(((t - y0) / 86400000 + 1) / 7)
  }

  minWidth: 0
  padding: 9
  active: popup.visible
  text: clock.date.toLocaleString(Qt.locale(),
    format.replace(/ww/g, String(isoWeek(clock.date)).padStart(2, "0")))

  onClicked: b => {
    if (b === Qt.RightButton) alt = !alt
    else if (b === Qt.LeftButton) popup.toggle()
  }

  Dropdown {
    id: popup
    target: root
    padding: 10
    onVisibleChanged: if (visible) calendar.reset()
    Calendar { id: calendar; isoWeek: root.isoWeek }
  }
}
