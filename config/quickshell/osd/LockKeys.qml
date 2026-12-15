import QtQuick
import Quickshell
import Quickshell.Io

// Caps Lock / Num Lock state.
// Hyprland emits no event for lock keys, so there are two paths:
//  1. Event path (preferred): non-consuming Hyprland binds on Caps_Lock /
//     Num_Lock call `qs ipc call osd capsLock` / `numLock`, which reads
//     `hyprctl devices -j` (main keyboard) once. The first such call turns
//     path 2 off for the rest of the session, so with the binds applied
//     nothing is polled.
//  2. Fallback: read the keyboard LED files in /sys/class/leds (sysfs has no
//     inotify) every `pollInterval` ms. That is a 2-byte read per LED, no
//     process spawn. Only runs while such LEDs exist.
Scope {
  id: root
  property bool pollEnabled: true
  property int pollInterval: 400
  property var capsLeds: []
  property var numLeds: []
  property int caps: -1             // -1 unknown, 0 off, 1 on
  property int num: -1

  signal capsToggled(bool on)
  signal numToggled(bool on)

  function update(c, n, force) {
    const oc = caps, on = num
    caps = c ? 1 : 0
    num = n ? 1 : 0
    if (force === "caps" || (oc >= 0 && oc !== caps)) capsToggled(caps === 1)
    if (force === "num" || (on >= 0 && on !== num)) numToggled(num === 1)
  }

  // --- path 1: hyprctl on demand --------------------------------------------
  property string want: ""
  Process {
    id: devices
    command: ["hyprctl", "devices", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const kbs = JSON.parse(this.text).keyboards || []
          const kb = kbs.find(k => k.main) || kbs[0]
          if (kb) root.update(kb.capsLock, kb.numLock, root.want)
        } catch (e) { console.warn("osd: hyprctl devices:", e) }
        root.want = ""
      }
    }
  }
  // The bind fires on key press; give the keymap state a moment to flip.
  Timer { id: readSoon; interval: 60; onTriggered: devices.running = true }
  function query(which) {
    pollEnabled = false
    want = which
    readSoon.restart()
  }

  // --- path 2: LED polling --------------------------------------------------
  Process {
    running: true
    command: ["sh", "-c", "ls -d /sys/class/leds/input*::capslock /sys/class/leds/input*::numlock 2>/dev/null; true"]
    stdout: StdioCollector {
      onStreamFinished: {
        const l = this.text.split("\n").filter(s => s)
        root.capsLeds = l.filter(s => s.endsWith("::capslock"))
        root.numLeds = l.filter(s => s.endsWith("::numlock"))
        devices.running = true   // initial state, shown nowhere
      }
    }
  }
  Instantiator {
    id: capsFiles
    model: root.capsLeds
    delegate: FileView { required property string modelData; path: modelData + "/brightness"; blockLoading: true }
  }
  Instantiator {
    id: numFiles
    model: root.numLeds
    delegate: FileView { required property string modelData; path: modelData + "/brightness"; blockLoading: true }
  }
  function ledState(inst) {
    for (let i = 0; i < inst.count; i++) {
      const f = inst.objectAt(i)
      f.reload()
      if (parseInt(f.text()) > 0) return true
    }
    return false
  }
  Timer {
    interval: root.pollInterval
    repeat: true
    running: root.pollEnabled && (root.capsLeds.length + root.numLeds.length) > 0
    property bool primed: false
    onTriggered: {
      const c = root.ledState(capsFiles), n = root.ledState(numFiles)
      // First LED read only sets the baseline (LEDs and hyprctl may disagree).
      if (!primed) { primed = true; root.caps = c ? 1 : 0; root.num = n ? 1 : 0 }
      else root.update(c, n, "")
    }
  }
}
