import QtQuick
import Quickshell

// Session menu. Lock is hyprlock (~/.config/hypr/hyprlock.conf), also SUPER + L.
BarButton {
  id: root
  icon: ""
  active: popup.visible
  onClicked: popup.toggle()

  function run(cmd) {
    popup.visible = false
    Quickshell.execDetached(["sh", "-c", cmd])
  }

  Dropdown {
    id: popup
    target: root
    align: "right"
    padding: 4
    Column {
      MenuItem {
        icon: Theme.glyph(0xF033E)
        text: "Lock"
        onTriggered: root.run("pidof hyprlock || hyprlock")
      }
      MenuItem {
        icon: Theme.glyph(0xF04B2)
        text: "Suspend"
        onTriggered: root.run("systemctl suspend")
      }
      MenuItem {
        icon: Theme.glyph(0xF0343)
        text: "Log out"
        // Same as SUPER + M in hyprland.lua.
        onTriggered: root.run("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'")
      }
      MenuItem {
        icon: Theme.glyph(0xF0709)
        text: "Reboot"
        onTriggered: root.run("systemctl reboot")
      }
      MenuItem {
        icon: Theme.glyph(0xF05B3)
        text: "Reboot to Windows"
        // One-shot UEFI BootNext to Windows Boot Manager, BootOrder untouched.
        onTriggered: root.run("sudo -n /usr/local/bin/reboot-to-windows")
      }
      MenuItem {
        icon: Theme.glyph(0xF061A)
        text: "Reboot to UEFI"
        onTriggered: root.run("systemctl reboot --firmware-setup")
      }
      MenuItem {
        icon: ""
        text: "Shut down"
        onTriggered: root.run("systemctl poweroff")
      }
    }
  }
}
