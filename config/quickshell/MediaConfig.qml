pragma Singleton
import QtQuick
import Quickshell

// Mouse bindings for the bar's media widget (Media.qml). Each slot takes one
// action name:
//   "flyout"        open / close the media flyout
//   "playPause"     play / pause the current player
//   "next"          next track
//   "previous"      previous track
//   "cycleOutput"   switch to the next audio output device (shows the OSD)
//   "appVolumeUp"   raise the current player's own app volume (its PipeWire stream)
//   "appVolumeDown" lower it
//   "none"          do nothing
Singleton {
  readonly property string leftClick: "flyout"
  readonly property string rightClick: "playPause"
  readonly property string middleClick: "cycleOutput"
  readonly property string scrollUp: "appVolumeUp"
  readonly property string scrollDown: "appVolumeDown"

  // Step for appVolumeUp / appVolumeDown (0.05 = 5 %).
  readonly property real volumeStep: 0.05
}
