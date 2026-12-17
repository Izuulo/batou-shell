import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Pipewire

// Output volume. Left: mixer popup (output + device, input + device,
// per-app streams, pavucontrol). Right: mute. Middle: mic mute. Scroll: ±5 %.
BarButton {
  id: root
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  readonly property bool ready: sink !== null && sink.audio !== null
  readonly property bool micReady: source !== null && source.audio !== null
  readonly property real vol: ready ? sink.audio.volume : 0
  readonly property bool muted: ready ? sink.audio.muted : true
  readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
  readonly property var sources: Pipewire.nodes.values.filter(n => !n.isSink && !n.isStream && n.audio
                                   && (n.properties["media.class"] || "").indexOf("Audio/Source") === 0)
  // Playback streams (apps). media.class is only known once a node is bound,
  // so all streams are tracked below.
  readonly property var allStreams: Pipewire.nodes.values.filter(n => n.isStream && n.audio)
  readonly property var streams: allStreams.filter(n => (n.properties["media.class"] || "") === "Stream/Output/Audio")

  PwObjectTracker { objects: [root.sink, root.source].concat(root.allStreams).concat(root.sources) }

  minWidth: 0
  scrollable: true
  active: popup.visible
  icon: muted || vol <= 0 ? Theme.glyph(0xF075F) : vol >= 0.67 ? Theme.glyph(0xF057E) : vol >= 0.34 ? Theme.glyph(0xF0580) : Theme.glyph(0xF057F)
  text: ready ? Math.round(vol * 100) + "%" : ""
  color: muted ? Theme.faint : Theme.text

  function clamp(v) { return Math.max(0, Math.min(1, v)) }
  function setVolume(v) { if (ready) { sink.audio.muted = false; sink.audio.volume = clamp(v) } }
  function nodeName(n) { return n.description || n.nickname || n.name }
  function appName(n) {
    const p = n.properties
    return p["application.name"] || n.description || n.name || "Unknown"
  }
  function appIcon(n) {
    const p = n.properties
    const cands = [p["application.icon-name"], p["application.process.binary"],
                   (p["application.name"] || "").toLowerCase()]
    for (const c of cands) {
      if (!c) continue
      const e = DesktopEntries.heuristicLookup(c)
      if (e && e.icon) { const ep = Quickshell.iconPath(e.icon, true); if (ep !== "") return ep }
      const q = Quickshell.iconPath(c, true)
      if (q !== "") return q
    }
    return Quickshell.iconPath("audio-volume-high", "multimedia-volume-control")
  }

  onScrolled: s => setVolume(vol + s * 0.05)
  onClicked: b => {
    if (b === Qt.RightButton && ready) sink.audio.muted = !sink.audio.muted
    else if (b === Qt.MiddleButton && micReady) source.audio.muted = !source.audio.muted
    else if (b === Qt.LeftButton) popup.toggle()
  }

  // Mute toggle (glyph) + slider, for one PwNode.

  Dropdown {
    id: popup
    target: root
    padding: 4
    Column {
      spacing: 2

      // Output
      MixerHeader { label: "Output"; value: root.muted ? "muted" : Math.round(root.vol * 100) + "%" }
      MixerVolRow { node: root.sink; onGlyph: Theme.glyph(0xF057E); offGlyph: Theme.glyph(0xF075F) }
      Item { width: 1; height: 2 }
      Repeater {
        model: root.sinks
        MenuItem {
          required property var modelData
          icon: root.sink && modelData.id === root.sink.id ? Theme.glyph(0xF043E) : Theme.glyph(0xF043D)
          text: root.nodeName(modelData)
          highlighted: root.sink !== null && modelData.id === root.sink.id
          onTriggered: Pipewire.preferredDefaultAudioSink = modelData
        }
      }

      // Input
      MixerSep { visible: root.sources.length > 0 }
      MixerHeader {
        visible: root.sources.length > 0
        label: "Input"
        value: !root.micReady ? "" : root.source.audio.muted ? "muted" : Math.round(root.source.audio.volume * 100) + "%"
      }
      MixerVolRow {
        visible: root.micReady
        node: root.source
        onGlyph: Theme.glyph(0xF036C)
        offGlyph: Theme.glyph(0xF036D)
      }
      Item { width: 1; height: 2; visible: root.sources.length > 0 }
      Repeater {
        model: root.sources
        MenuItem {
          required property var modelData
          icon: root.source && modelData.id === root.source.id ? Theme.glyph(0xF043E) : Theme.glyph(0xF043D)
          text: root.nodeName(modelData)
          highlighted: root.source !== null && modelData.id === root.source.id
          onTriggered: Pipewire.preferredDefaultAudioSource = modelData
        }
      }

      // Applications
      MixerSep { visible: root.streams.length > 0 }
      MixerHeader { visible: root.streams.length > 0; label: "Applications"; value: "" }
      Repeater {
        model: root.streams
        Column {
          id: app
          required property var modelData
          spacing: 0
          Item {
            width: Theme.menuWidth
            height: 20
            IconImage {
              id: appIco
              x: 8
              anchors.verticalCenter: parent.verticalCenter
              implicitSize: 14
              source: root.appIcon(app.modelData)
            }
            Text {
              anchors.left: appIco.right
              anchors.leftMargin: 8
              anchors.right: pct.left
              anchors.rightMargin: 6
              anchors.verticalCenter: parent.verticalCenter
              elide: Text.ElideRight
              text: root.appName(app.modelData)
              color: Theme.text
              font.family: Theme.font
              font.pixelSize: Theme.smallSize
            }
            Text {
              id: pct
              anchors.right: parent.right
              anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              text: !app.modelData.audio ? "" : app.modelData.audio.muted ? "muted"
                    : Math.round(app.modelData.audio.volume * 100) + "%"
              color: Theme.textDim
              font.family: Theme.font
              font.pixelSize: Theme.smallSize
            }
          }
          MixerVolRow { node: app.modelData; onGlyph: Theme.glyph(0xF057E); offGlyph: Theme.glyph(0xF075F) }
        }
      }

      MixerSep {}
      MenuItem {
        icon: Theme.glyph(0xF0493)
        text: "Sound settings…"
        onTriggered: { popup.visible = false; Quickshell.execDetached(["pavucontrol"]) }
      }
    }
  }
}
