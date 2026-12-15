import QtQuick

// Thin divider row in the volume mixer.
Item {
  width: Theme.menuWidth
  height: 9
  Rectangle { anchors.centerIn: parent; width: parent.width - 12; height: 1; color: Theme.divider }
}
