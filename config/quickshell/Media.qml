import QtQuick
import Quickshell.Services.Mpris

// Now playing, right of the clock: glyph + "artist — title", with the
// now-playing-deck's underline progress bar.
// Left: play/pause. Middle: next. Right: previous. Scroll: player volume.
BarButton {
  id: root
  readonly property var player: {
    const ps = Mpris.players.values.filter(p => p.playbackState !== MprisPlaybackState.Stopped && p.trackTitle)
    return ps.find(p => p.isPlaying) || ps[0] || null
  }

  visible: player !== null
  minWidth: 0
  scrollable: true
  icon: player && player.isPlaying ? Theme.glyph(0xF03E4) : Theme.glyph(0xF040A)  // pause / play
  iconSize: Theme.iconSize - 1
  color: player && player.isPlaying ? Theme.text : Theme.textDim
  text: !player ? "" : (player.trackArtist ? player.trackArtist + " — " : "") + player.trackTitle

  onClicked: b => {
    if (!player) return
    if (b === Qt.LeftButton) player.togglePlaying()
    else if (b === Qt.MiddleButton && player.canGoNext) player.next()
    else if (b === Qt.RightButton && player.canGoPrevious) player.previous()
  }
  onScrolled: s => {
    if (player && player.volumeSupported)
      player.volume = Math.max(0, Math.min(1, player.volume + s * 0.05))
  }

  // position doesn't notify on its own while playing.
  Timer {
    interval: 1000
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
}
