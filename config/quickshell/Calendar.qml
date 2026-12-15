import QtQuick

// Month grid with ISO week numbers. Scroll or the arrows change the month.
Column {
  id: cal
  property var isoWeek
  property int year: new Date().getFullYear()
  property int month: new Date().getMonth()
  readonly property var locale: Qt.locale()
  // Monday first, so rows line up with the ISO week numbers.
  readonly property int firstDay: 1
  readonly property int cell: 30
  property date today: new Date()

  function reset() {
    today = new Date()
    year = today.getFullYear()
    month = today.getMonth()
  }
  function step(n) {
    const d = new Date(year, month + n, 1)
    year = d.getFullYear()
    month = d.getMonth()
  }

  spacing: 6

  Item {
    width: grid.width
    height: 24
    BarButton {
      anchors.left: parent.left
      icon: ""
      iconSize: 10
      minWidth: 24
      implicitHeight: 24
      onClicked: cal.step(-1)
    }
    Text {
      anchors.centerIn: parent
      text: new Date(cal.year, cal.month, 1).toLocaleString(cal.locale, "MMMM yyyy")
      color: Theme.text
      font.family: Theme.font
      font.pixelSize: Theme.fontSize + 1
      font.weight: Font.Medium
    }
    BarButton {
      anchors.right: parent.right
      icon: ""
      iconSize: 10
      minWidth: 24
      implicitHeight: 24
      onClicked: cal.step(1)
    }
  }

  Grid {
    id: grid
    columns: 8
    spacing: 0

    // Header: week column + weekday names.
    Repeater {
      model: 8
      Text {
        required property int index
        width: cal.cell
        height: 22
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: index === 0 ? "W"
            : cal.locale.dayName((cal.firstDay + index - 1) % 7, Locale.ShortFormat).slice(0, 2)
        color: index === 0 ? Theme.faint : Theme.accent
        font.family: Theme.font
        font.pixelSize: Theme.smallSize
      }
    }

    // 6 rows x (week + 7 days).
    Repeater {
      model: 48
      Item {
        id: c
        required property int index
        readonly property int row: Math.floor(index / 8)
        readonly property int col: index % 8
        readonly property int offset: (new Date(cal.year, cal.month, 1).getDay() - cal.firstDay + 7) % 7
        readonly property date day: new Date(cal.year, cal.month, 1 - offset + row * 7 + Math.max(0, col - 1))
        readonly property bool inMonth: day.getMonth() === cal.month
        readonly property bool isToday: day.toDateString() === cal.today.toDateString()

        width: cal.cell
        height: 24

        Rectangle {
          anchors.fill: parent
          anchors.margins: 1
          visible: c.col > 0 && c.isToday
          color: Theme.hover
          radius: Theme.innerRadius
          border.width: 1
          border.color: Theme.accent
        }
        Text {
          anchors.centerIn: parent
          text: c.col === 0 ? cal.isoWeek(c.day) : c.day.getDate()
          color: c.col === 0 ? Theme.faint : c.isToday ? Theme.bone : c.inMonth ? Theme.text : Theme.faint
          font.family: Theme.font
          font.pixelSize: c.col === 0 ? Theme.smallSize : Theme.fontSize
        }
      }
    }
  }

  WheelHandler {
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    property real acc: 0
    onWheel: e => {
      acc += e.angleDelta.y
      if (acc >= 120) { acc = 0; cal.step(-1) }
      else if (acc <= -120) { acc = 0; cal.step(1) }
    }
  }
}
