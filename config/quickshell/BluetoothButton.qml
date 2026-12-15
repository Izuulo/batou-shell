import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Left: devices menu (connect/disconnect paired devices). Right: adapter power.
BarButton {
  id: root
  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property var devices: adapter ? adapter.devices.values.filter(d => d.paired) : []
  readonly property bool connected: devices.some(d => d.connected)

  visible: adapter !== null
  active: popup.visible
  icon: !adapter || !adapter.enabled ? Theme.glyph(0xF00B2)
      : connected ? Theme.glyph(0xF00B1) : ""
  color: adapter && adapter.enabled ? Theme.text : Theme.faint

  onClicked: b => {
    if (b === Qt.RightButton && adapter) adapter.enabled = !adapter.enabled
    else if (b === Qt.LeftButton) popup.toggle()
  }

  Dropdown {
    id: popup
    target: root
    padding: 4
    Column {
      MenuItem {
        icon: root.adapter && root.adapter.enabled ? "" : ""
        text: root.adapter && root.adapter.enabled ? "Bluetooth on" : "Bluetooth off"
        onTriggered: if (root.adapter) root.adapter.enabled = !root.adapter.enabled
      }
      Rectangle { width: Theme.menuWidth; height: 9; color: "transparent"
        Rectangle { anchors.centerIn: parent; width: parent.width - 12; height: 1; color: Theme.divider } }
      Repeater {
        model: root.devices
        MenuItem {
          required property var modelData
          enabled: root.adapter && root.adapter.enabled
          icon: modelData.connected ? Theme.glyph(0xF00B1) : ""
          text: modelData.name || modelData.deviceName || modelData.address
          trailing: modelData.connected && modelData.batteryAvailable
            ? Math.round(modelData.battery * 100) + "%" : modelData.connected ? "connected" : ""
          highlighted: modelData.connected
          onTriggered: modelData.connected ? modelData.disconnect() : modelData.connect()
        }
      }
      MenuItem {
        visible: root.devices.length === 0
        enabled: false
        text: "No paired devices"
      }
      MenuItem {
        icon: ""
        text: "bluetoothctl"
        onTriggered: { popup.visible = false; Quickshell.execDetached(["kitty", "-e", "bluetoothctl"]) }
      }
    }
  }
}
