import QtQuick
import Quickshell
import Quickshell.Io

// Claude subscription usage. Bar: "5: 42%  7: 18%" (5-hour session, 7-day weekly). Left click: flyout
// with every limit, reset times and a refresh button. Right click: refresh.
// Data: ~/.local/bin/claude-usage (reads Claude Code's OAuth token itself,
// prints normalized JSON). Polls every 5 min; on open if older than 1 min.
BarButton {
  id: root
  property var usage: null          // last good result (or the helper's cached one)
  property string error: ""
  property string errorKind: ""
  property real lastAttempt: 0
  property real now: Date.now()

  readonly property var limits: usage && usage.limits ? usage.limits : []
  readonly property var session: limits.find(l => l.kind === "session") || null
  readonly property var weekly: limits.find(l => l.kind === "weekly_all") || null
  readonly property real warnAt: usage && usage.meter ? usage.meter.warning : 75
  readonly property real critAt: usage && usage.meter ? usage.meter.critical : 90

  function levelColor(p, severity) {
    if (p >= 100 || severity === "exceeded") return Theme.active
    if (p >= critAt || severity === "critical") return Theme.warning
    if (p >= warnAt || severity === "warning") return Theme.urgent
    if (p >= 50) return Theme.bone
    return Theme.text
  }
  function rel(ms) {
    let m = Math.max(0, Math.round((ms - now) / 60000))
    if (m < 1) return "now"
    const d = Math.floor(m / 1440), h = Math.floor(m % 1440 / 60)
    m = m % 60
    return d > 0 ? d + "d " + h + "h" : h > 0 ? h + "h " + m + "m" : m + "m"
  }
  function when(ms) {
    const d = new Date(ms), t = new Date(now)
    return Qt.formatDateTime(d, d.toDateString() === t.toDateString() ? "HH:mm" : "ddd d MMM HH:mm")
  }
  function ago(ms) {
    const m = Math.floor((now - ms) / 60000)
    return m < 1 ? "just now" : m < 60 ? m + " min ago" : Math.floor(m / 60) + " h " + (m % 60) + " min ago"
  }
  function pct(p) { return Math.round(p) + "%" }

  function refresh() {
    if (proc.running) return
    lastAttempt = Date.now()
    proc.running = true
  }

  minWidth: 0
  active: popup.visible
  // No icon/text: the two-tone label row below replaces BarButton's own.
  implicitWidth: inline.implicitWidth + 2 * padding
  function valueColor(l) {
    return !l ? Theme.textDim : error !== "" ? Theme.faint : levelColor(l.percent, l.severity)
  }

  Row {
    id: inline
    anchors.centerIn: parent
    spacing: 0
    Repeater {
      model: [{ label: "5:", lim: root.session }, { label: "7:", lim: root.weekly }]
      Row {
        required property var modelData
        required property int index
        spacing: 3
        leftPadding: index > 0 ? 8 : 0
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: parent.modelData.label
          color: Theme.textDim
          font.family: Theme.font
          font.pixelSize: Theme.fontSize
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: parent.modelData.lim ? root.pct(parent.modelData.lim.percent) : (root.error !== "" ? "!" : "…")
          color: root.valueColor(parent.modelData.lim)
          font.family: Theme.font
          font.pixelSize: Theme.fontSize
        }
      }
    }
  }

  onClicked: b => {
    if (b === Qt.RightButton) refresh()
    else if (b === Qt.LeftButton) popup.toggle()
  }

  Process {
    id: proc
    command: [Quickshell.env("HOME") + "/.local/bin/claude-usage"]
    stdout: StdioCollector {
      onStreamFinished: {
        let d = null
        try { d = JSON.parse(text) } catch (e) {}
        if (!d) { root.error = "bad helper output"; root.errorKind = "parse"; return }
        if (d.ok) {
          root.usage = d
          root.error = ""
          root.errorKind = ""
        } else {
          if (!root.usage && d.stale) root.usage = d.stale
          root.error = d.error || "unknown error"
          root.errorKind = d.error_kind || ""
        }
        root.now = Date.now()
      }
    }
    onExited: code => {
      if (code !== 0) { root.error = "helper failed (exit " + code + ")"; root.errorKind = "helper" }
    }
  }

  Timer {
    interval: 5 * 60 * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }
  // Keeps "updated N min ago" / "resets in" current.
  Timer {
    interval: 30000
    running: true
    repeat: true
    onTriggered: root.now = Date.now()
  }

  Dropdown {
    id: popup
    target: root
    padding: 6
    onVisibleChanged: if (visible) {
      root.now = Date.now()
      if (Date.now() - root.lastAttempt > 60000) root.refresh()
    }

    Column {
      width: 260
      spacing: 0

      MixerHeader { width: parent.width; label: "Claude usage"; value: "" }

      Repeater {
        model: root.limits
        Column {
          id: lim
          required property var modelData
          readonly property color c: root.levelColor(modelData.percent, modelData.severity)
          width: parent.width
          spacing: 3
          topPadding: 4
          bottomPadding: 6

          Item {
            width: parent.width
            height: 16
            Text {
              x: 8
              anchors.verticalCenter: parent.verticalCenter
              text: lim.modelData.label
              color: Theme.text
              font.family: Theme.font
              font.pixelSize: Theme.smallSize
            }
            Text {
              anchors.right: parent.right
              anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              text: root.pct(lim.modelData.percent)
              color: lim.c
              font.family: Theme.font
              font.pixelSize: Theme.smallSize
              font.weight: Font.Medium
            }
          }
          Rectangle {
            x: 8
            width: parent.width - 16
            height: 4
            radius: 2
            color: Theme.divider
            Rectangle {
              width: parent.width * Math.max(0, Math.min(1, lim.modelData.percent / 100))
              height: parent.height
              radius: parent.radius
              color: lim.c
              Behavior on width { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
            }
          }
          Text {
            x: 8
            visible: lim.modelData.resets_at !== null
            text: lim.modelData.resets_at === null ? ""
                : "resets " + root.when(lim.modelData.resets_at) + " · in " + root.rel(lim.modelData.resets_at)
            color: Theme.textDim
            font.family: Theme.font
            font.pixelSize: Theme.smallSize - 1
          }
        }
      }

      // Extra usage (pay-as-you-go credits beyond the plan).
      MixerSep { width: parent.width; visible: !!(root.usage && root.usage.extra) }
      MixerHeader {
        width: parent.width
        visible: !!(root.usage && root.usage.extra)
        label: "Extra usage"
        value: {
          const e = root.usage && root.usage.extra
          if (!e) return ""
          if (!e.enabled) return "off"
          if (e.used !== null && e.limit !== null)
            return e.used.toFixed(2) + " / " + e.limit.toFixed(2) + " " + e.currency
          return e.percent !== null ? root.pct(e.percent) : "on"
        }
      }

      // Weekly split by surface (share of the weekly limit).
      MixerSep { width: parent.width; visible: breakdown.count > 0 }
      MixerHeader { width: parent.width; visible: breakdown.count > 0; label: "This week by surface"; value: "" }
      Repeater {
        id: breakdown
        model: root.usage && root.usage.breakdown ? root.usage.breakdown : []
        Item {
          required property var modelData
          width: parent.width
          height: 16
          Text {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            text: parent.modelData.label
            color: Theme.textDim
            font.family: Theme.font
            font.pixelSize: Theme.smallSize
          }
          Text {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: root.pct(parent.modelData.percent_of_limit)
            color: Theme.textDim
            font.family: Theme.font
            font.pixelSize: Theme.smallSize
          }
        }
      }

      MixerSep { width: parent.width }

      // Error (stale data stays visible above).
      Text {
        visible: root.error !== ""
        x: 8
        width: parent.width - 16
        wrapMode: Text.Wrap
        bottomPadding: 4
        text: Theme.glyph(0xF0026) + "  " + root.error + (root.usage ? " · showing last data" : "")
        color: Theme.urgent
        font.family: Theme.font
        font.pixelSize: Theme.smallSize
      }

      // Footer: age + refresh.
      Item {
        width: parent.width
        height: 24
        Text {
          x: 8
          anchors.verticalCenter: parent.verticalCenter
          text: proc.running ? "updating…"
              : root.usage && root.usage.fetched_at ? "updated " + root.ago(root.usage.fetched_at)
              : "no data yet"
          color: Theme.textDim
          font.family: Theme.font
          font.pixelSize: Theme.smallSize
        }
        BarButton {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          implicitHeight: 24
          minWidth: 24
          padding: 6
          iconSize: Theme.smallSize + 1
          fontSize: Theme.smallSize
          icon: Theme.glyph(0xF0450)   // md-refresh
          text: "Refresh"
          color: proc.running ? Theme.faint : Theme.text
          onClicked: root.refresh()
        }
      }
    }
  }
}
