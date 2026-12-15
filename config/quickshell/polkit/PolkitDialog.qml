import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Polkit
import qs

// Polkit authentication agent (replaces polkit-kde-agent). A Batou card centred
// on the focused monitor whenever an app asks for admin rights (pkexec, udisks,
// printers, ...). Enter submits, Esc or an outside click cancels.
Scope {
  id: root

  readonly property var flow: agent.flow
  // Hidden as soon as the request is finished or the user cancelled, even if
  // polkit is slow to tear the flow down (a stuck full-screen overlay with
  // exclusive keyboard focus would lock the user out).
  property bool dismissed: false
  readonly property bool shown: agent.isActive && flow !== null
                                && !flow.isCompleted && !dismissed
  property var targetScreen: Quickshell.screens.length ? Quickshell.screens[0] : null
  property bool busy: false

  PolkitAgent {
    id: agent
    onIsRegisteredChanged: console.info("polkit agent registered:", isRegistered)
    onAuthenticationRequestStarted: {
      const mon = Hyprland.focusedMonitor
      const scr = mon ? Quickshell.screens.find(s => s.name === mon.name) : null
      if (scr) root.targetScreen = scr
      root.busy = false
      root.dismissed = false
      input.text = ""
    }
    onIsActiveChanged: if (!isActive) root.dismissed = false
  }

  // Emergency exit, also bound in Hyprland: `qs ipc call polkit cancel`.
  IpcHandler {
    target: "polkit"
    function cancel(): void { root.cancel() }
  }

  // Failsafe: never keep the overlay up for more than 2 minutes.
  Timer {
    interval: 120000
    running: root.shown
    onTriggered: root.cancel()
  }

  Connections {
    target: root.flow
    ignoreUnknownSignals: true
    // A wrong password: polkit asks again; clear the field and show the error.
    function onAuthenticationFailed() { root.busy = false; input.text = ""; shake.restart() }
    function onIsResponseRequiredChanged() {
      if (root.flow && root.flow.isResponseRequired) { root.busy = false; input.forceActiveFocus() }
    }
  }

  function submit() {
    if (!flow || busy || !flow.isResponseRequired) return
    busy = true
    flow.submit(input.text)
    input.text = ""
  }

  function cancel() {
    dismissed = true
    busy = false
    input.text = ""
    if (flow && !flow.isCompleted) flow.cancelAuthenticationRequest()
  }

  PanelWindow {
    id: win
    visible: root.shown
    screen: root.targetScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#59000000"

    WlrLayershell.namespace: "quickshell-polkit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    onVisibleChanged: if (visible) input.forceActiveFocus()

    MouseArea {
      anchors.fill: parent
      onClicked: root.cancel()
    }

    Rectangle {
      id: card
      width: 400
      height: body.implicitHeight + 2 * 18
      anchors.centerIn: parent
      color: Theme.popupBg
      radius: Theme.radius
      border.width: Theme.border
      border.color: Theme.borderColor

      // Swallow clicks so they don't cancel.
      MouseArea { anchors.fill: parent }

      transform: Translate { id: shakeT }
      SequentialAnimation {
        id: shake
        loops: 1
        NumberAnimation { target: shakeT; property: "x"; to: 8; duration: 45 }
        NumberAnimation { target: shakeT; property: "x"; to: -8; duration: 70 }
        NumberAnimation { target: shakeT; property: "x"; to: 5; duration: 60 }
        NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 45 }
      }

      Column {
        id: body
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
        spacing: 12

        Row {
          spacing: 12
          width: parent.width

          Item {
            width: 36; height: 36
            Image {
              id: icon
              anchors.fill: parent
              sourceSize: Qt.size(36, 36)
              source: root.flow && root.flow.iconName
                      ? Quickshell.iconPath(root.flow.iconName, true) : ""
              visible: status === Image.Ready
            }
            Text {
              anchors.centerIn: parent
              visible: !icon.visible
              text: Theme.glyph(0xf033e)   // nf-md-lock
              color: Theme.accent
              font.family: Theme.font
              font.pixelSize: 28
            }
          }

          Column {
            width: parent.width - 48
            spacing: 4
            anchors.verticalCenter: parent.verticalCenter
            Text {
              text: "Authentication required"
              color: Theme.bone
              font.family: Theme.font
              font.pixelSize: Theme.fontSize + 2
              font.bold: true
            }
            Text {
              width: parent.width
              text: root.flow ? root.flow.message : ""
              color: Theme.text
              font.family: Theme.font
              font.pixelSize: Theme.fontSize
              wrapMode: Text.Wrap
            }
          }
        }

        Text {
          width: parent.width
          visible: text.length > 0
          text: {
            if (!root.flow) return ""
            const id = root.flow.selectedIdentity
            const who = id ? (id.displayName || id.name || "") : ""
            return who ? "as " + who : ""
          }
          color: Theme.textDim
          font.family: Theme.font
          font.pixelSize: Theme.smallSize
          elide: Text.ElideRight
        }

        Rectangle {
          width: parent.width
          height: 32
          radius: Theme.innerRadius
          color: "#33000000"
          border.width: 1
          border.color: input.activeFocus ? Theme.accent : Theme.divider

          TextInput {
            id: input
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text
            selectionColor: Theme.pressed
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            echoMode: root.flow && root.flow.responseVisible ? TextInput.Normal : TextInput.Password
            passwordCharacter: "•"
            enabled: !root.busy
            focus: true
            clip: true
            Keys.onReturnPressed: root.submit()
            Keys.onEnterPressed: root.submit()
            Keys.onEscapePressed: root.cancel()

            Text {
              anchors.verticalCenter: parent.verticalCenter
              visible: input.text.length === 0
              text: root.busy ? "Checking…"
                    : (root.flow && root.flow.inputPrompt
                       ? root.flow.inputPrompt.replace(/:\s*$/, "") : "Password")
              color: Theme.faint
              font: input.font
            }
          }
        }

        Text {
          width: parent.width
          visible: text.length > 0
          text: root.flow ? root.flow.supplementaryMessage : ""
          color: root.flow && root.flow.supplementaryIsError ? Theme.urgent : Theme.textDim
          font.family: Theme.font
          font.pixelSize: Theme.smallSize
          wrapMode: Text.Wrap
        }

        Row {
          anchors.right: parent.right
          spacing: 8

          Repeater {
            model: [
              { label: "Cancel", primary: false },
              { label: "Authenticate", primary: true }
            ]
            delegate: Rectangle {
              required property var modelData
              width: lbl.implicitWidth + 28
              height: 28
              radius: Theme.innerRadius
              color: ma.pressed ? Theme.pressed
                     : (ma.containsMouse || modelData.primary ? Theme.hover : "transparent")
              border.width: 1
              border.color: modelData.primary ? Theme.accent : Theme.divider
              opacity: modelData.primary && root.busy ? 0.5 : 1

              Text {
                id: lbl
                anchors.centerIn: parent
                text: modelData.label
                color: modelData.primary ? Theme.bone : Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
              }
              MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: modelData.primary ? root.submit() : root.cancel()
              }
            }
          }
        }
      }
    }
  }
}
