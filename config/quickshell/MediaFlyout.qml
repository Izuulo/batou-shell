import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

// Media flyout under the bar's media widget (Media.qml): cover, track, seek
// bar, transport, shuffle/loop, player switcher, the player's own volume and
// the output device. Esc or an outside click closes it.
Dropdown {
  id: fly
  property var media                       // the Media bar button
  readonly property var player: media ? media.player : null
  readonly property int w: 300

  padding: 6
  onVisibleChanged: if (visible) keys.forceActiveFocus()

  function fmt(sec) {
    if (!(sec >= 0) || !isFinite(sec)) return "0:00"
    sec = Math.floor(sec)
    const h = Math.floor(sec / 3600), m = Math.floor(sec % 3600 / 60), s = sec % 60
    return (h > 0 ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(s).padStart(2, "0")
  }
  function playerIcon(p) {
    if (!p) return ""
    for (const c of [p.desktopEntry, p.identity]) {
      if (!c) continue
      const e = DesktopEntries.heuristicLookup(c)
      if (e && e.icon) { const ip = Quickshell.iconPath(e.icon, true); if (ip !== "") return ip }
    }
    return Quickshell.iconPath("multimedia-player", "audio-x-generic")
  }
  function nodeName(n) { return n ? (n.description || n.nickname || n.name || "") : "" }

  Column {
    id: col
    width: fly.w
    spacing: 4

    // Esc closes; holds keyboard focus only while the popup is mapped.
    Item {
      id: keys
      width: 1; height: 0
      focus: true
      Keys.onEscapePressed: fly.visible = false
    }

    // Player name, and a switcher when there are several players.
    Item {
      width: fly.w
      height: 22
      IconImage {
        id: pIcon
        x: 4
        anchors.verticalCenter: parent.verticalCenter
        implicitSize: 14
        source: fly.playerIcon(fly.player)
      }
      Text {
        anchors.left: pIcon.right
        anchors.leftMargin: 8
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: fly.player ? (fly.player.identity || "Player") : "Nothing playing"
        color: Theme.accent
        font.family: Theme.font
        font.pixelSize: Theme.smallSize
      }
    }

    // Cover + track info.
    Row {
      spacing: 10
      Rectangle {
        width: 84; height: 84
        radius: Theme.radius
        color: "#33000000"
        clip: true
        Image {
          id: art
          anchors.fill: parent
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
          sourceSize: Qt.size(168, 168)
          source: fly.player && fly.player.trackArtUrl ? fly.player.trackArtUrl : ""
          visible: status === Image.Ready
        }
        Text {
          anchors.centerIn: parent
          visible: !art.visible
          text: Theme.glyph(0xF075A)      // music note
          color: Theme.faint
          font.family: Theme.font
          font.pixelSize: 34
        }
      }
      Column {
        width: fly.w - 94
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        Text {
          width: parent.width
          text: fly.player ? (fly.player.trackTitle || "Unknown title") : ""
          color: Theme.bone
          font.family: Theme.font
          font.pixelSize: Theme.fontSize + 1
          font.bold: true
          wrapMode: Text.Wrap
          maximumLineCount: 2
          elide: Text.ElideRight
        }
        Text {
          width: parent.width
          visible: text !== ""
          text: fly.player ? (fly.player.trackArtist || "") : ""
          color: Theme.text
          font.family: Theme.font
          font.pixelSize: Theme.fontSize
          elide: Text.ElideRight
        }
        Text {
          width: parent.width
          visible: text !== ""
          text: fly.player ? (fly.player.trackAlbum || "") : ""
          color: Theme.textDim
          font.family: Theme.font
          font.pixelSize: Theme.smallSize
          elide: Text.ElideRight
        }
      }
    }

    // Seek bar.
    Column {
      width: fly.w
      visible: fly.player !== null && fly.player.lengthSupported && fly.player.length > 0
      Slider {
        x: 4
        width: fly.w - 8
        value: fly.player && fly.player.length > 0 ? fly.player.position / fly.player.length : 0
        enabled: fly.player !== null && fly.player.canSeek && fly.player.positionSupported
        onMoved: v => { if (fly.player && fly.player.canSeek) fly.player.position = v * fly.player.length }
      }
      Item {
        width: fly.w
        height: 14
        Text {
          x: 4
          text: fly.player ? fly.fmt(fly.player.position) : ""
          color: Theme.textDim
          font.family: Theme.font
          font.pixelSize: Theme.smallSize
        }
        Text {
          anchors.right: parent.right
          anchors.rightMargin: 4
          text: fly.player ? fly.fmt(fly.player.length) : ""
          color: Theme.textDim
          font.family: Theme.font
          font.pixelSize: Theme.smallSize
        }
      }
    }

    // Transport: shuffle · previous · play/pause · next · loop
    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: 6
      component Ctl: Rectangle {
        id: ctl
        property string glyph
        property bool on: false
        property bool big: false
        signal hit()
        width: big ? 36 : 28
        height: 28
        radius: Theme.innerRadius
        opacity: enabled ? 1 : 0.35
        color: cm.pressed ? Theme.pressed : (cm.containsMouse || big) ? Theme.hover : "transparent"
        border.width: big ? 1 : 0
        border.color: Theme.accent
        Text {
          anchors.centerIn: parent
          text: ctl.glyph
          color: ctl.on || ctl.big ? Theme.bone : Theme.text
          font.family: Theme.font
          font.pixelSize: ctl.big ? Theme.iconSize + 5 : Theme.iconSize + 2
        }
        MouseArea {
          id: cm
          anchors.fill: parent
          hoverEnabled: true
          enabled: ctl.enabled
          onClicked: ctl.hit()
        }
      }
      Ctl {
        visible: fly.player !== null && fly.player.shuffleSupported
        glyph: fly.player && fly.player.shuffle ? Theme.glyph(0xF049D) : Theme.glyph(0xF049E)
        on: fly.player !== null && fly.player.shuffle
        onHit: fly.player.shuffle = !fly.player.shuffle
      }
      Ctl {
        glyph: Theme.glyph(0xF04AE)
        enabled: fly.player !== null && fly.player.canGoPrevious
        onHit: fly.player.previous()
      }
      Ctl {
        big: true
        glyph: fly.player && fly.player.isPlaying ? Theme.glyph(0xF03E4) : Theme.glyph(0xF040A)
        enabled: fly.player !== null && fly.player.canTogglePlaying
        onHit: fly.player.togglePlaying()
      }
      Ctl {
        glyph: Theme.glyph(0xF04AD)
        enabled: fly.player !== null && fly.player.canGoNext
        onHit: fly.player.next()
      }
      Ctl {
        visible: fly.player !== null && fly.player.loopSupported
        readonly property int ls: fly.player ? fly.player.loopState : MprisLoopState.None
        glyph: ls === MprisLoopState.Track ? Theme.glyph(0xF0458)
             : ls === MprisLoopState.Playlist ? Theme.glyph(0xF0456) : Theme.glyph(0xF0457)
        on: ls !== MprisLoopState.None
        onHit: fly.player.loopState = ls === MprisLoopState.None ? MprisLoopState.Playlist
                                    : ls === MprisLoopState.Playlist ? MprisLoopState.Track
                                    : MprisLoopState.None
      }
    }

    // Player switcher.
    MixerSep { width: fly.w; visible: Mpris.players.values.length > 1 }
    MixerHeader { width: fly.w; visible: Mpris.players.values.length > 1; label: "Players"; value: "" }
    Repeater {
      model: Mpris.players.values.length > 1 ? Mpris.players.values : []
      MenuItem {
        required property var modelData
        width: fly.w
        icon: modelData.isPlaying ? Theme.glyph(0xF040A) : ""
        text: (modelData.identity || "Player") + (modelData.trackTitle ? "  ·  " + modelData.trackTitle : "")
        highlighted: modelData === fly.player
        onTriggered: fly.media.selected = modelData
      }
    }

    // The player's own volume (its PipeWire stream).
    MixerSep { width: fly.w; visible: fly.media.playerStreams.length > 0 }
    MixerHeader {
      width: fly.w
      visible: fly.media.playerStreams.length > 0
      label: "App volume"
      readonly property var s: fly.media.playerStreams.length ? fly.media.playerStreams[0] : null
      value: !s || !s.audio ? "" : s.audio.muted ? "muted" : Math.round(s.audio.volume * 100) + "%"
    }
    MixerVolRow {
      width: fly.w
      visible: fly.media.playerStreams.length > 0
      node: fly.media.playerStreams.length ? fly.media.playerStreams[0] : null
      onGlyph: ""
      offGlyph: ""
    }

    // Output device.
    MixerSep { width: fly.w }
    MixerHeader { width: fly.w; label: "Output"; value: fly.nodeName(fly.media.sink) }
    Repeater {
      model: fly.media.sinks
      MenuItem {
        required property var modelData
        width: fly.w
        icon: fly.media.sink && modelData.id === fly.media.sink.id ? "" : ""
        text: fly.nodeName(modelData)
        highlighted: fly.media.sink !== null && modelData.id === fly.media.sink.id
        onTriggered: Pipewire.preferredDefaultAudioSink = modelData
      }
    }
  }
}
