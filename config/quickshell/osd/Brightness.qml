import QtQuick
import Quickshell
import Quickshell.Io

// Brightness backend for the OSD. Picks, at startup:
//   "backlight": /sys/class/backlight/<dev> (watched with inotify; set via
//                brightnessctl if installed, otherwise read-only)
//   "ddcutil":   external monitors over DDC/CI (needs ddcutil + i2c-dev)
//   "none":      nothing to control; the OSD can still be fed by IPC.
// Emits changed(percent) whenever a new value is known.
Scope {
  id: root
  property string backend: "none"
  property string device: ""        // backlight name
  property var ddcBuses: []         // i2c bus numbers of DDC-capable displays
  property bool hasBrightnessctl: false
  property real percent: -1         // last known 0..100, -1 unknown
  property int maxRaw: 0
  property bool busy: false
  property int pending: -1          // ddcutil target queued while busy

  signal changed(real percent)
  signal unavailable()

  Process {
    running: true
    command: ["sh", "-c",
      "for d in /sys/class/backlight/*; do [ -e \"$d/brightness\" ] && echo \"backlight=${d##*/}\" && break; done;" +
      "command -v brightnessctl >/dev/null && echo brightnessctl=1;" +
      "command -v ddcutil >/dev/null && [ -e /dev/i2c-0 ] && echo ddcutil=1; true"]
    stdout: StdioCollector {
      onStreamFinished: {
        const lines = this.text.split("\n")
        for (const l of lines) {
          if (l.startsWith("backlight=")) { root.device = l.slice(10); root.backend = "backlight" }
          else if (l === "brightnessctl=1") root.hasBrightnessctl = true
          else if (l === "ddcutil=1" && root.backend === "none") root.backend = "ddcutil"
        }
        if (root.backend === "ddcutil") ddcDetect.running = true
      }
    }
  }

  // --- backlight -----------------------------------------------------------
  FileView {
    id: maxFile
    blockLoading: true
    path: root.backend === "backlight" ? "/sys/class/backlight/" + root.device + "/max_brightness" : ""
    onLoaded: root.maxRaw = parseInt(text()) || 0
  }
  FileView {
    id: curFile
    path: root.backend === "backlight" ? "/sys/class/backlight/" + root.device + "/brightness" : ""
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      if (root.maxRaw <= 0) root.maxRaw = parseInt(maxFile.text()) || 0
      if (root.maxRaw <= 0) return
      const p = 100 * (parseInt(text()) || 0) / root.maxRaw
      const first = root.percent < 0
      root.percent = p
      if (!first) root.changed(p)
    }
  }

  // --- ddcutil -------------------------------------------------------------
  Process {
    id: ddcDetect
    command: ["ddcutil", "detect", "--brief"]
    stdout: StdioCollector {
      onStreamFinished: {
        const buses = []
        const re = /\/dev\/i2c-(\d+)/g
        let m
        while ((m = re.exec(this.text)) !== null) buses.push(parseInt(m[1]))
        root.ddcBuses = buses
        if (buses.length > 0) { ddcGet.command = ["ddcutil", "--bus", String(buses[0]), "getvcp", "10", "--brief"]; ddcGet.running = true }
        else root.backend = "none"
      }
    }
  }
  Process {
    id: ddcGet
    // "VCP 10 C <cur> <max>"
    stdout: StdioCollector {
      onStreamFinished: {
        const f = this.text.trim().split(/\s+/)
        if (f.length >= 5 && f[0] === "VCP") root.percent = 100 * parseInt(f[3]) / Math.max(1, parseInt(f[4]))
      }
    }
  }
  Process {
    id: ddcSet
    onExited: {
      root.busy = false
      if (root.pending >= 0) { const p = root.pending; root.pending = -1; root.ddcApply(p) }
    }
  }
  function ddcApply(p) {
    if (busy) { pending = p; return }
    busy = true
    const v = String(Math.round(p))
    ddcSet.command = ["sh", "-c", ddcBuses.map(b =>
      "ddcutil --bus " + b + " --noverify --sleep-multiplier 0.5 setvcp 10 " + v).join(" & ") + "; wait"]
    ddcSet.running = true
  }

  // --- API -----------------------------------------------------------------
  function set(p) {
    p = Math.max(0, Math.min(100, p))
    if (backend === "backlight") {
      if (hasBrightnessctl) Quickshell.execDetached(["brightnessctl", "-q", "-d", device, "set", Math.round(p) + "%"])
      else { unavailable(); return }
      // curFile's inotify reports the result.
    } else if (backend === "ddcutil" && ddcBuses.length > 0) {
      percent = p
      ddcApply(p)
      changed(p)          // DDC has no change notification; report the target
    } else {
      unavailable()
    }
  }
  function step(delta) { set((percent < 0 ? 50 : percent) + delta) }
}
