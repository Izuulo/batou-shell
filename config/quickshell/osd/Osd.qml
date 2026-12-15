import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import qs

// On-screen display: volume, mic mute, default output, brightness, lock keys,
// keyboard layout, track changes, plus `qs ipc call osd ...` (see IpcHandler).
// One small card, bottom-centre of the focused monitor; fades/slides in,
// updates in place while shown, hides after `timeout` ms.
Scope {
  id: root

  // --- settings --------------------------------------------------------------
  property bool showMedia: true          // track-change OSD (Mpris)
  // Players whose automatic track changes are not shown (Firefox switches
  // media between tabs/videos on its own). Media keys still show them.
  property var quietPlayers: ["firefox"]
  property bool showLayout: true
  property bool showLockKeys: true
  property int timeout: 1500
  property int animMs: 150
  property int slide: 12                 // slide distance, px
  property real bottomOffset: 0.12       // > 1: pixels above the bottom edge; else a fraction of the monitor height
  property real volumeStep: 0.05
  property real volumeLimit: 1.0         // like `wpctl -l 1.0`
  property int brightnessStep: 5         // percent

  // --- current card ---------------------------------------------------------
  property bool shown: false
  property string kind: "text"
  property string icon: ""
  property string title: ""
  property string text: ""
  property real value: 0
  property bool dim: false
  property string art: ""
  property var targetScreen: Quickshell.screens[0]

  // Changes during startup (Pipewire binding, LED baselines, Mpris
  // metadata of already-running players) are not shown.
  property bool armed: false
  Timer { running: true; interval: 2000; onTriggered: root.armed = true }

  function focusedScreen() {
    const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
  }

  function pop(o) {
    if (!shown) targetScreen = focusedScreen()
    kind = o.kind || "text"
    icon = o.icon || ""
    title = o.title || ""
    text = o.text || ""
    value = o.value !== undefined ? Math.max(0, Math.min(1, o.value)) : 0
    dim = !!o.dim
    art = o.art || ""
    shown = true
    hideTimer.restart()
  }
  function hide() { shown = false; hideTimer.stop() }
  Timer { id: hideTimer; interval: root.timeout; onTriggered: root.shown = false }

  // --- glyphs (Nerd Font) -----------------------------------------------------
  readonly property string gVolMute: ""
  readonly property string gVolOff: ""
  readonly property string gVolLow: ""
  readonly property string gVolHigh: ""
  readonly property string gMic: Theme.glyph(0xF036C)
  readonly property string gMicOff: Theme.glyph(0xF036D)
  readonly property string gSpeaker: Theme.glyph(0xF04C3)
  readonly property string gHeadphones: Theme.glyph(0xF02CB)
  readonly property string gBright: Theme.glyph(0xF00E0)
  readonly property string gBrightLow: Theme.glyph(0xF00DE)
  readonly property string gCaps: Theme.glyph(0xF0632)
  readonly property string gNum: Theme.glyph(0xF03A0)
  readonly property string gKeyboard: Theme.glyph(0xF030C)
  readonly property string gMusic: Theme.glyph(0xF075A)
  readonly property string gPlay: Theme.glyph(0xF040A)
  readonly property string gPause: Theme.glyph(0xF03E4)

  // --- audio -------------------------------------------------------------------
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  readonly property bool sinkReady: sink !== null && sink.audio !== null
  PwObjectTracker { objects: [root.sink, root.source] }

  property int sinkId: -1
  property real lastVol: -1
  property bool lastMuted: false
  property int sourceId: -1
  property int lastMicMuted: -1

  function volIcon(v, m) { return m || v <= 0.005 ? gVolMute : v >= 0.67 ? gVolHigh : v >= 0.34 ? gVolLow : gVolOff }
  function nodeName(n) { return n ? (n.description || n.nickname || n.name || "") : "" }
  function sinkIcon(n) {
    const s = (nodeName(n) + " " + (n ? n.name : "")).toLowerCase()
    return /head|cloud|buds|earphone|hyperx|arctis|bluez/.test(s) ? gHeadphones : gSpeaker
  }

  function showVolume(withName) {
    if (!sinkReady) return
    const v = sink.audio.volume, m = sink.audio.muted
    pop({ kind: "progress", icon: withName ? sinkIcon(sink) : volIcon(v, m),
          title: withName ? nodeName(sink) : "",
          text: m ? "mute" : Math.round(v * 100) + "%", value: v, dim: m })
  }

  // Volume / mute of the current default sink. First values after a sink
  // (re)binds are only recorded.
  function sinkAudioChanged() {
    if (!sinkReady || sink.id !== sinkId) return
    const v = sink.audio.volume, m = sink.audio.muted
    const changed = lastVol >= 0 && (Math.abs(v - lastVol) > 0.001 || m !== lastMuted)
    lastVol = v; lastMuted = m
    if (changed && armed && !deviceSettle.running) showVolume(false)
  }
  Connections {
    target: root.sinkReady ? root.sink.audio : null
    function onVolumeChanged() { root.sinkAudioChanged() }
    function onMutedChanged() { root.sinkAudioChanged() }
  }
  // Default sink switched: wait for its audio to bind, then show the name.
  onSinkChanged: {
    if (!sink) return                         // transient null while switching
    const switched = sinkId !== -1 && sink.id !== sinkId
    sinkId = sink.id
    lastVol = -1
    if (switched && armed) deviceSettle.restart()
    else baseline.restart()
  }
  Timer { id: baseline; interval: 50; onTriggered: root.sinkAudioChanged() }
  Timer {
    id: deviceSettle
    interval: 400
    onTriggered: {
      if (root.sinkReady) { root.lastVol = root.sink.audio.volume; root.lastMuted = root.sink.audio.muted }
      root.showVolume(true)
    }
  }

  // Microphone mute of the default source.
  function sourceAudioChanged() {
    if (!source || !source.audio || source.id !== sourceId) return
    const m = source.audio.muted ? 1 : 0
    const changed = lastMicMuted >= 0 && m !== lastMicMuted
    lastMicMuted = m
    if (changed && armed) showMic()
  }
  function showMic() {
    if (!source || !source.audio) return
    const m = source.audio.muted
    pop({ kind: "text", icon: m ? gMicOff : gMic, text: m ? "Microphone muted" : "Microphone on",
          title: nodeName(source), dim: m })
  }
  Connections {
    target: root.source && root.source.audio ? root.source.audio : null
    function onMutedChanged() { root.sourceAudioChanged() }
  }
  onSourceChanged: {
    if (!source) return
    sourceId = source.id
    lastMicMuted = -1
    micBaseline.restart()
  }
  Timer { id: micBaseline; interval: 50; onTriggered: root.sourceAudioChanged() }

  function setVolume(v) {
    if (!sinkReady) return
    sink.audio.volume = Math.max(0, Math.min(volumeLimit, v))
    showVolume(false)                       // also when already at the limit
  }

  // --- brightness ----------------------------------------------------------------
  Brightness {
    id: brightness
    onChanged: p => { if (root.armed) root.showBrightness(p) }
    onUnavailable: root.pop({ kind: "text", icon: root.gBrightLow, dim: true,
      text: "No brightness control",
      title: brightness.backend === "backlight" ? "install brightnessctl" : "needs ddcutil + i2c-dev" })
  }
  function showBrightness(p) {
    pop({ kind: "progress", icon: p < 50 ? gBrightLow : gBright, text: Math.round(p) + "%", value: p / 100 })
  }

  // --- lock keys -------------------------------------------------------------------
  LockKeys {
    id: locks
    onCapsToggled: on => { if (root.showLockKeys && root.armed) root.pop({ kind: "text", icon: root.gCaps, text: on ? "Caps Lock on" : "Caps Lock off", dim: !on }) }
    onNumToggled: on => { if (root.showLockKeys && root.armed) root.pop({ kind: "text", icon: root.gNum, text: on ? "Num Lock on" : "Num Lock off", dim: !on }) }
  }

  // --- keyboard layout ---------------------------------------------------------------
  // activelayout fires once per keyboard device; collapse them.
  property string lastLayoutShown: ""
  property real lastLayoutAt: 0
  Connections {
    target: Hyprland
    function onRawEvent(e) {
      if (e.name !== "activelayout" || !root.showLayout || !root.armed) return
      const i = e.data.lastIndexOf(",")       // "<keyboard>,<layout name>"
      const layout = i >= 0 ? e.data.slice(i + 1) : e.data
      const now = Date.now()
      if (layout === root.lastLayoutShown && now - root.lastLayoutAt < 500) return
      root.lastLayoutShown = layout
      root.lastLayoutAt = now
      root.pop({ kind: "text", icon: root.gKeyboard, text: layout })
    }
  }

  // --- media (Mpris) ---------------------------------------------------------------
  readonly property var player: {
    const ps = Mpris.players.values.filter(p => p.playbackState !== MprisPlaybackState.Stopped && p.trackTitle)
    return ps.find(p => p.isPlaying) || ps[0] || Mpris.players.values[0] || null
  }
  function showTrack(p) {
    if (!p || !p.trackTitle) return
    pop({ kind: "media", icon: p.isPlaying ? gMusic : gPause, text: p.trackTitle,
          title: p.trackArtist || p.trackAlbum || p.identity || "", art: p.trackArtUrl || "",
          dim: !p.isPlaying })
  }
  property var trackKeys: ({})
  // Time of the last media-key action (IPC playPause/next/previous).
  property real explicitAt: 0
  function isQuiet(p) {
    const names = [p.desktopEntry, p.identity, p.dbusName].filter(n => n).map(n => n.toLowerCase())
    return quietPlayers.some(q => names.some(n => n.indexOf(q) >= 0))
  }
  property var pendingPlayer: null
  Timer { id: trackSettle; interval: 150; onTriggered: root.showTrack(root.pendingPlayer) }
  Instantiator {
    model: Mpris.players
    delegate: Connections {
      required property var modelData
      target: modelData
      // Browsers re-send metadata on seek/pause; only a new title counts.
      function onPostTrackChanged() {
        const p = modelData
        const key = p.trackTitle + "\u0001" + p.trackArtist
        const old = root.trackKeys[p.dbusName]
        root.trackKeys[p.dbusName] = key
        if (!root.showMedia || !root.armed || old === undefined || old === key || !p.trackTitle) return
        if (p.playbackState !== MprisPlaybackState.Playing && p !== root.player) return
        if (root.isQuiet(p) && Date.now() - root.explicitAt > 3000) return
        root.pendingPlayer = p
        trackSettle.restart()
      }
      Component.onCompleted: root.trackKeys[modelData.dbusName] = modelData.trackTitle + "\u0001" + modelData.trackArtist
    }
  }

  // --- window ---------------------------------------------------------------------
  PanelWindow {
    id: win
    screen: root.targetScreen
    visible: root.shown || card.opacity > 0.01
    color: "transparent"
    anchors.bottom: true
    margins.bottom: root.bottomOffset > 1 ? Math.round(root.bottomOffset)
                  : Math.round((screen ? screen.height : 1080) * root.bottomOffset)
    exclusionMode: ExclusionMode.Ignore
    // Fixed size, card centred at the bottom: no resize jumps between kinds.
    implicitWidth: 560
    implicitHeight: 72 + root.slide
    mask: Region {}                       // never takes input
    WlrLayershell.namespace: "quickshell-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    OsdCard {
      id: card
      kind: root.kind
      icon: root.icon
      title: root.title
      text: root.text
      value: root.value
      dim: root.dim
      art: root.art
      opacity: root.shown ? 1 : 0
      x: Math.round((win.width - width) / 2)
      y: win.height - height - offset
      property real offset: root.shown ? root.slide : 0
      Behavior on opacity { NumberAnimation { duration: root.animMs; easing.type: Easing.OutCubic } }
      Behavior on offset { NumberAnimation { duration: root.animMs; easing.type: Easing.OutCubic } }
      Behavior on value { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
    }
  }

  // --- IPC ---------------------------------------------------------------------------
  // qs ipc call osd <function> [args]
  IpcHandler {
    target: "osd"

    // generic
    function message(icon: string, text: string): void { root.pop({ kind: "text", icon: icon, text: text }) }
    function message2(icon: string, text: string, subtitle: string): void { root.pop({ kind: "text", icon: icon, text: text, title: subtitle }) }
    // value: 0..1, or 0..100 if > 1
    function progress(icon: string, text: string, value: real): void {
      const v = value > 1 ? value / 100 : value
      root.pop({ kind: "progress", icon: icon, title: text, text: Math.round(v * 100) + "%", value: v })
    }
    function hide(): void { root.hide() }

    // output volume (Pipewire default sink)
    function volumeUp(): void { if (root.sinkReady) root.setVolume(root.sink.audio.volume + root.volumeStep) }
    function volumeDown(): void { if (root.sinkReady) root.setVolume(root.sink.audio.volume - root.volumeStep) }
    function setVolume(percent: int): void { root.setVolume(percent / 100) }
    function toggleMute(): void { if (root.sinkReady) { root.sink.audio.muted = !root.sink.audio.muted; root.showVolume(false) } }
    function showVolume(): void { root.showVolume(false) }
    function getVolume(): string { return root.sinkReady ? Math.round(root.sink.audio.volume * 100) + (root.sink.audio.muted ? " muted" : "") : "" }
    // microphone (default source)
    function toggleMicMute(): void { if (root.source && root.source.audio) { root.source.audio.muted = !root.source.audio.muted; root.showMic() } }

    // media (Mpris; replaces playerctl)
    function playPause(): void { const p = root.player; root.explicitAt = Date.now(); if (p && p.canTogglePlaying) { p.togglePlaying(); root.pendingPlayer = p; trackSettle.restart() } }
    function next(): void { const p = root.player; root.explicitAt = Date.now(); if (p && p.canGoNext) p.next() }
    function previous(): void { const p = root.player; root.explicitAt = Date.now(); if (p && p.canGoPrevious) p.previous() }
    function nowPlaying(): void { root.showTrack(root.player) }

    // brightness
    function brightness(percent: real): void { root.showBrightness(percent > 1 || percent === 0 ? percent : percent * 100) }  // display only
    function setBrightness(percent: int): void { brightness.set(percent) }
    function brightnessUp(): void { brightness.step(root.brightnessStep) }
    function brightnessDown(): void { brightness.step(-root.brightnessStep) }
    function brightnessBackend(): string { return brightness.backend }

    // lock keys (bind non-consuming on Caps_Lock / Num_Lock)
    function capsLock(): void { locks.query("caps") }
    function numLock(): void { locks.query("num") }
  }
}
