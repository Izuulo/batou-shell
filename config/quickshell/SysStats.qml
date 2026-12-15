pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CPU and memory usage (0..1) from /proc, every 2 s.
Singleton {
  id: root
  property real cpu: 0
  property real mem: 0
  property var last: null

  function parse(text) {
    const lines = text.split("\n")

    const f = lines[0].trim().split(/\s+/).slice(1).map(Number)
    const idle = f[3] + (f[4] || 0)
    const total = f.reduce((a, b) => a + b, 0)
    if (last) {
      const dt = total - last.total
      if (dt > 0) root.cpu = 1 - (idle - last.idle) / dt
    }
    last = { idle: idle, total: total }

    const m = {}
    lines.forEach(l => {
      const p = l.split(/:\s+/)
      if (p.length === 2) m[p[0]] = parseInt(p[1])
    })
    if (m.MemTotal) root.mem = 1 - m.MemAvailable / m.MemTotal
  }

  Process {
    id: proc
    command: ["sh", "-c", "head -n1 /proc/stat; grep -E '^Mem(Total|Available):' /proc/meminfo"]
    stdout: StdioCollector { onStreamFinished: root.parse(text) }
  }

  Timer {
    interval: 2000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: proc.running = true
  }
}
