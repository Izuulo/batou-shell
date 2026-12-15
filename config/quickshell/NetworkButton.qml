import QtQuick
import Quickshell
import Quickshell.Networking

// Ethernet / wifi strength / disconnected. Click: nm-connection-editor.
BarButton {
  id: root
  readonly property var devs: Networking.devices.values
  readonly property var wired: devs.find(d => d.type === DeviceType.Wired && d.connected) || null
  readonly property var wifiDev: devs.find(d => d.type === DeviceType.Wifi) || null
  readonly property var wifiNet: wifiDev ? wifiDev.networks.values.find(n => n.connected) || null : null
  readonly property bool limited: Networking.connectivity !== NetworkConnectivity.Full
    && Networking.connectivity !== NetworkConnectivity.Unknown

  readonly property var wifiIcons: [0xF092F, 0xF091F, 0xF0922, 0xF0925, 0xF0928]

  icon: wired ? Theme.glyph(limited ? 0xF0202 : 0xF0200)
      : wifiNet ? Theme.glyph(limited ? 0xF0929 : wifiIcons[Math.min(4, Math.floor(wifiNet.signalStrength * 5))])
      : Theme.glyph(0xF092E)
  color: wired || wifiNet ? (limited ? Theme.warning : Theme.text) : Theme.faint

  onClicked: Quickshell.execDetached(["nm-connection-editor"])
}
