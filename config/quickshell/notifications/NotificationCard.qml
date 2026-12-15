import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs

// One notification, used for the popups and in the history panel.
// Left click: default action (popup: also just hides it when there is none).
// Right click / ×: dismiss. Hovering pauses the countdown.
Rectangle {
  id: card
  property var notif: null
  property bool popup: true
  property int timeout: 0            // ms; 0 = stays until dismissed
  property real remaining: 1
  signal expired()

  readonly property int nid: notif ? notif.id : -1
  readonly property bool critical: notif !== null && notif.urgency === NotificationUrgency.Critical
  readonly property var buttons: notif ? notif.actions.filter(a => a.identifier !== "default" && a.text) : []
  readonly property bool hasDefault: notif !== null && notif.actions.some(a => a.identifier === "default")
  readonly property string iconSource: {
    if (!notif) return ""
    const icon = notif.appIcon || (notif.desktopEntry && DesktopEntries.byId(notif.desktopEntry)
      ? DesktopEntries.byId(notif.desktopEntry).icon : "")
    if (!icon) return ""
    if (icon.includes("/")) return resolve(icon)
    return Quickshell.iconPath(icon, true)
  }
  // Named icons (image://icon/<name>, e.g. `notify-send -i name`) go through
  // the icon theme and are dropped when it lacks them, instead of Qt's
  // checkerboard placeholder.
  function resolve(src) {
    if (!src) return ""
    if (src.startsWith("image://icon/")) return Quickshell.iconPath(src.slice(13), true)
    if (src.startsWith("/")) return "file://" + src
    return src
  }
  readonly property string imageSource: notif ? resolve(notif.image) : ""
  readonly property var progress: notif && notif.hints && notif.hints.value !== undefined
    ? Math.max(0, Math.min(100, Number(notif.hints.value))) : null

  width: 380
  implicitHeight: content.implicitHeight + 24
  radius: Theme.radius
  color: Theme.popupBg
  border.width: Theme.border
  border.color: critical ? Theme.urgent : Theme.borderColor

  HoverHandler { id: hover }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: card.hasDefault ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: m => {
      if (m.button === Qt.RightButton) NotifService.dismiss(card.nid)
      else if (m.button === Qt.MiddleButton) NotifService.hidePopups()
      else if (card.hasDefault) NotifService.activate(card.nid)
      else if (card.popup) NotifService.expirePopup(card.nid)
    }
  }

  ColumnLayout {
    id: content
    x: 12
    y: 12
    width: card.width - 24
    spacing: 6

    // App icon · app name · age · close
    RowLayout {
      Layout.fillWidth: true
      spacing: 6
      IconImage {
        visible: card.iconSource !== ""
        implicitSize: 14
        source: card.iconSource
        asynchronous: true
      }
      Text {
        Layout.fillWidth: true
        elide: Text.ElideRight
        text: card.notif ? (card.notif.appName || "Notification") : ""
        color: Theme.textDim
        font.family: Theme.font
        font.pixelSize: Theme.smallSize
      }
      Text {
        text: NotifService.ago(card.nid)
        color: Theme.textDim
        font.family: Theme.font
        font.pixelSize: Theme.smallSize
      }
      Rectangle {
        implicitWidth: 18
        implicitHeight: 18
        radius: Theme.innerRadius
        color: closeArea.containsMouse ? Theme.hover : "transparent"
        Text {
          anchors.centerIn: parent
          text: ""
          color: closeArea.containsMouse ? Theme.text : Theme.textDim
          font.family: Theme.font
          font.pixelSize: 10
        }
        MouseArea {
          id: closeArea
          anchors.fill: parent
          hoverEnabled: true
          onClicked: NotifService.dismiss(card.nid)
        }
      }
    }

    // Image · summary + body
    RowLayout {
      Layout.fillWidth: true
      spacing: 10
      ClippingRectangle {
        visible: card.imageSource !== ""
        Layout.preferredWidth: 48
        Layout.preferredHeight: 48
        Layout.alignment: Qt.AlignTop
        radius: Theme.innerRadius
        color: "transparent"
        Image {
          anchors.fill: parent
          source: card.imageSource
          fillMode: Image.PreserveAspectCrop
          sourceSize.width: 96
          sourceSize.height: 96
          asynchronous: true
          onStatusChanged: if (status === Image.Error) parent.visible = false
        }
      }
      ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        Text {
          Layout.fillWidth: true
          visible: text !== ""
          text: card.notif ? card.notif.summary : ""
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          maximumLineCount: 2
          elide: Text.ElideRight
          color: Theme.text
          font.family: Theme.font
          font.pixelSize: Theme.fontSize + 1
          font.weight: Font.Medium
        }
        Text {
          Layout.fillWidth: true
          visible: text !== ""
          text: card.notif ? card.notif.body : ""
          textFormat: Text.StyledText
          wrapMode: Text.Wrap
          maximumLineCount: card.popup ? 4 : 8
          elide: Text.ElideRight
          color: "#bcb9b2"
          linkColor: Theme.bone
          font.family: Theme.font
          font.pixelSize: Theme.fontSize
          onLinkActivated: link => Qt.openUrlExternally(link)
        }
      }
    }

    // Progress hint (e.g. downloads, volume notifications from scripts).
    Rectangle {
      visible: card.progress !== null
      Layout.fillWidth: true
      Layout.topMargin: 2
      implicitHeight: 4
      radius: 2
      color: Theme.faint
      Rectangle {
        width: parent.width * (card.progress || 0) / 100
        height: parent.height
        radius: 2
        color: Theme.bone
      }
    }

    // Action buttons.
    Flow {
      visible: card.buttons.length > 0
      Layout.fillWidth: true
      spacing: 6
      Repeater {
        model: card.buttons
        Rectangle {
          required property var modelData
          width: Math.max(64, label.implicitWidth + 20)
          height: 24
          radius: Theme.innerRadius
          color: actionArea.pressed ? Theme.pressed : actionArea.containsMouse ? Theme.hover : "#1affffff"
          border.width: 1
          border.color: "#383735"
          Text {
            id: label
            anchors.centerIn: parent
            text: modelData.text
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.smallSize
          }
          MouseArea {
            id: actionArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: NotifService.invokeAction(card.nid, modelData)
          }
        }
      }
    }

    // Inline reply (messengers that support it).
    Rectangle {
      visible: card.notif !== null && card.notif.hasInlineReply
      Layout.fillWidth: true
      implicitHeight: 26
      radius: Theme.innerRadius
      color: "#121212"
      border.width: 1
      border.color: reply.activeFocus ? Theme.accent : "#383735"
      TextInput {
        id: reply
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
        clip: true
        onAccepted: {
          if (text === "" || !card.notif) return
          card.notif.sendInlineReply(text)
          NotifService.removePopup(card.nid)
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          visible: reply.text === ""
          text: card.notif && card.notif.inlineReplyPlaceholder ? card.notif.inlineReplyPlaceholder : "Reply…"
          color: Theme.faint
          font: reply.font
        }
      }
    }
  }

  // Countdown line along the bottom edge; pauses while hovered.
  Rectangle {
    visible: card.popup && card.timeout > 0
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Theme.border
    x: Theme.radius
    height: 2
    width: (card.width - 2 * Theme.radius) * card.remaining
    color: Theme.accent
    opacity: 0.6
  }

  NumberAnimation {
    target: card
    property: "remaining"
    from: 1
    to: 0
    duration: Math.max(1, card.timeout)
    running: card.popup && card.timeout > 0
    paused: running && (hover.hovered || reply.activeFocus)
    onFinished: card.expired()
  }
}
