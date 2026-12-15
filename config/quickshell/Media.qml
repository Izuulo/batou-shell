import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

// Now playing, right of the clock: glyph + "artist — title", with the
// now-playing-deck's underline progress bar. Mouse bindings come from
// MediaConfig.qml (default: left = flyout, right = play/pause,
// middle = next output device, scroll = the player's own app volume).
BarButton {
  id: root

  // A player picked in the flyout wins while it exists; otherwise the
  // playing one, else the first with a track.
  property var selected: null
  readonly property var player: {
    const all = Mpris.players.values
    if (selected && all.indexOf(selected) >= 0) return selected
    const ps = all.filter(p => p.playbackState !== MprisPlaybackState.Stopped && p.trackTitle)
    return ps.find(p => p.isPlaying) || ps[0] || null
  }

  // --- PipeWire: output devices and the player's own stream(s) ---------------
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
  readonly property var allStreams: Pipewire.nodes.values.filter(n => n.isStream && n.audio)
  readonly property var playerStreams: streamsFor(player)
  PwObjectTracker { objects: [root.sink].concat(root.allStreams) }

  // Names an MPRIS player goes by: desktop entry, identity, and the bus name
  // suffix ("org.mpris.MediaPlayer2.firefox.instance_1_47" -> "firefox").
  function playerKeys(p) {
    if (!p) return []
    const bus = (p.dbusName || "").replace(/^org\.mpris\.MediaPlayer2\./, "").split(".")[0]
    return [p.desktopEntry, p.identity, bus].filter(k => k).map(k => k.toLowerCase())
  }
  function streamsFor(p) {
    const keys = playerKeys(p)
    if (!keys.length) return []
    return allStreams.filter(n => {
      if ((n.properties["media.class"] || "") !== "Stream/Output/Audio") return false
      const names = [n.properties["application.process.binary"], n.properties["application.name"], n.name]
        .filter(s => s).map(s => s.toLowerCase())
      return names.some(s => keys.some(k => k === s || k.indexOf(s) >= 0 || s.indexOf(k) >= 0))
    })
  }

  // --- actions -------------------------------------------------------------------
  function appVolume() {
    const s = playerStreams.find(n => n.audio)
    if (s) return s.audio.volume
    return player && player.volumeSupported ? player.volume : -1
  }
  function changeAppVolume(step) {
    const ss = playerStreams.filter(n => n.audio)
    let v = -1
    if (ss.length) {
      v = Math.max(0, Math.min(1, ss[0].audio.volume + step))
      for (const s of ss) { s.audio.muted = false; s.audio.volume = v }
    } else if (player && player.volumeSupported) {
      v = Math.max(0, Math.min(1, player.volume + step))
      player.volume = v
    }
    if (v >= 0)
      Quickshell.execDetached(["qs", "ipc", "call", "osd", "progress",
                               Theme.glyph(0xF075A), player ? (player.identity || "Player") : "Player", String(v)])
  }
  function cycleOutput() {
    if (sinks.length < 2) return
    const i = sink ? sinks.findIndex(n => n.id === sink.id) : -1
    // The OSD shows the new device's name when the default sink changes.
    Pipewire.preferredDefaultAudioSink = sinks[(i + 1) % sinks.length]
  }
  function run(action) {
    const p = player
    switch (action) {
      case "flyout": flyout.toggle(); break
      case "playPause": if (p && p.canTogglePlaying) p.togglePlaying(); break
      case "next": if (p && p.canGoNext) p.next(); break
      case "previous": if (p && p.canGoPrevious) p.previous(); break
      case "cycleOutput": cycleOutput(); break
      case "appVolumeUp": changeAppVolume(MediaConfig.volumeStep); break
      case "appVolumeDown": changeAppVolume(-MediaConfig.volumeStep); break
    }
  }

  visible: player !== null && !!player.trackTitle
  minWidth: 0
  scrollable: true
  active: flyout.visible
  icon: player && player.isPlaying ? Theme.glyph(0xF03E4) : Theme.glyph(0xF040A)  // pause / play
  iconSize: Theme.iconSize - 1
  color: player && player.isPlaying ? Theme.text : Theme.textDim
  text: !player ? "" : (player.trackArtist ? player.trackArtist + " — " : "") + player.trackTitle

  onClicked: b => run(b === Qt.LeftButton ? MediaConfig.leftClick
                    : b === Qt.RightButton ? MediaConfig.rightClick
                    : b === Qt.MiddleButton ? MediaConfig.middleClick : "none")
  onScrolled: s => run(s > 0 ? MediaConfig.scrollUp : MediaConfig.scrollDown)

  // position doesn't notify on its own while playing.
  Timer {
    interval: flyout.visible ? 500 : 1000
    repeat: true
    running: root.player !== null && root.player.isPlaying && root.visible
    onTriggered: root.player.positionChanged()
  }

  Rectangle {
    anchors.left: parent.left
    anchors.bottom: parent.bottom
    anchors.leftMargin: root.padding
    height: 2
    color: Theme.accent
    visible: root.player !== null && root.player.lengthSupported && root.player.length > 0
    width: !visible ? 0 : (parent.width - 2 * root.padding)
      * Math.max(0, Math.min(1, root.player.position / root.player.length))
  }

  MediaFlyout {
    id: flyout
    target: root
    media: root
  }
}
