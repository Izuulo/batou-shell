pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// The notification daemon: owns org.freedesktop.Notifications, keeps the
// history (tracked notifications) and the list of popups on screen.
Singleton {
  id: root

  readonly property var tracked: server.trackedNotifications.values
  readonly property int count: tracked.length
  property alias dnd: settings.dnd

  // Popups on screen, newest first. Holds notification ids; the cards look
  // the notification up, so ListView add/remove transitions keep working.
  readonly property ListModel popups: ListModel {}
  readonly property int maxPopups: 5
  readonly property int defaultTimeout: 5000

  // Arrival times, by id (notifications carry no timestamp).
  property var times: ({})
  property date now: new Date()

  function find(id) { return tracked.find(n => n.id === id) || null }

  function timeoutFor(n) {
    if (!n || n.urgency === NotificationUrgency.Critical) return 0
    const t = n.expireTimeout
    if (t > 0) return t < 1000 ? t * 1000 : t   // seconds in 0.3; tolerate ms
    return defaultTimeout
  }

  function ago(id) {
    const t = times[id]
    if (!t) return ""
    const s = Math.max(0, (now - t) / 1000)
    if (s < 60) return "now"
    if (s < 3600) return Math.floor(s / 60) + "m"
    if (s < 86400) return Math.floor(s / 3600) + "h"
    return Qt.formatDateTime(t, "d MMM")
  }

  function popupIndex(id) {
    for (let i = 0; i < popups.count; i++)
      if (popups.get(i).nid === id) return i
    return -1
  }
  function removePopup(id) {
    const i = popupIndex(id)
    if (i >= 0) popups.remove(i)
  }

  // Popup timed out: it stays in the history unless it was transient.
  function expirePopup(id) {
    const n = find(id)
    removePopup(id)
    if (n && n.transient) n.expire()
  }
  function dismiss(id) {
    const n = find(id)
    removePopup(id)
    if (n) n.dismiss()
  }
  // Click on a notification: its default action (the app usually raises
  // itself). invoke() dismisses non-resident notifications by itself.
  function activate(id) {
    const n = find(id)
    if (!n) return
    removePopup(id)
    const action = n.actions.find(a => a.identifier === "default")
    if (action) action.invoke()
  }
  function invokeAction(id, action) {
    removePopup(id)
    action.invoke()
  }
  function hidePopups() { popups.clear() }
  function clearAll() {
    popups.clear()
    tracked.slice().forEach(n => n.dismiss())
  }

  NotificationServer {
    id: server
    keepOnReload: true
    persistenceSupported: true
    bodySupported: true
    bodyMarkupSupported: true
    bodyHyperlinksSupported: true
    actionsSupported: true
    imageSupported: true
    inlineReplySupported: true

    onNotification: n => {
      n.tracked = true
      const id = n.id
      const t = Object.assign({}, root.times)
      t[id] = new Date()
      root.times = t
      n.closed.connect(() => {
        root.removePopup(id)
        const rest = Object.assign({}, root.times)
        delete rest[id]
        root.times = rest
      })

      // A replacement (same id) moves back to the top with a fresh timer.
      root.removePopup(id)
      if (root.dnd && n.urgency !== NotificationUrgency.Critical) return
      root.popups.insert(0, { nid: id })
      while (root.popups.count > root.maxPopups) root.popups.remove(root.popups.count - 1)
    }
  }

  // Do not disturb survives restarts.
  FileView {
    path: Quickshell.statePath("notifications.json")
    printErrors: false
    onAdapterUpdated: writeAdapter()
    JsonAdapter {
      id: settings
      property bool dnd: false
    }
  }

  Timer {
    interval: 30000
    repeat: true
    running: true
    onTriggered: root.now = new Date()
  }
}
