import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root

  // Injected by omarchy-shell.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null

  property string fontFamily: Style.font.menuFamily
  // Deliberately the same tokens as the polkit (sudo) prompt, not a separate
  // [pinentry] theme section — the two dialogs should look identical and
  // stay that way as themes change.
  property color accent: Commons.Color.polkit.accent
  property color background: Commons.Color.polkit.background
  property color foreground: Commons.Color.polkit.text
  property color border: Commons.Color.polkit.border
  property color scrim: Commons.Color.polkit.scrim
  property var borderSpec: Border.surfaceSpec("polkit", "border", border, Math.max(1, Style.space(2)), "border-alpha")
  readonly property int cornerRadius: Style.cornerRadius
  property int contentMargin: Style.spacing.panelPadding
  property int fieldHeight: Math.max(Style.space(42), Style.spacing.controlHeight)
  readonly property int cardHeight: fieldHeight + contentMargin * 2
  readonly property int cardWidth: Math.min(Style.space(312), Math.max(Style.space(260), panel.width - Style.gapsOut * 2))

  property bool dialogVisible: false
  property string currentMessage: ""
  property bool askingForPin: false

  function beginRequest(payloadJson) {
    var payload = ({})
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = ({}) }

    // A newer request takes the dialog over; the earlier caller sees its socket
    // close, which it reads as cancelled.
    if (replySocket.item) root.finish(null)

    root.currentMessage = String(payload.message || "")
    root.askingForPin = payload.kind === "pin"
    passwordInput.text = ""
    replySocket.path = String(payload.socket || "")
    replySocket.active = true
    root.dialogVisible = true
    Qt.callLater(function() { passwordInput.forceActiveFocus() })
  }

  // The answer goes straight down the caller's socket: a password on a command
  // line can be read by every process, and one in a file by any that looks.
  function finish(value) {
    root.dialogVisible = false
    passwordInput.text = ""

    if (replySocket.item) {
      if (value) {
        replySocket.item.write(value + "\n")
        replySocket.item.flush()
      }
      replySocket.active = false
    }
  }

  function submit() {
    root.finish(passwordInput.text)
  }

  function cancel() {
    root.finish(null)
  }

  ShellIpc {
    target: "pinentry"

    function show(payloadJson: string): string {
      root.beginRequest(payloadJson)
      return "ok"
    }
  }

  // One socket per request, open for as long as its dialog is.
  LazyLoader {
    id: replySocket
    property string path: ""

    Socket {
      path: replySocket.path
      connected: true
      // The caller went away, so nobody is waiting for an answer.
      onConnectionStateChanged: if (!connected && root.dialogVisible) root.finish(null)
      onError: root.finish(null)
    }
  }

  PanelWindow {
    id: panel
    visible: root.dialogVisible
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omarchy-pinentry"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    Rectangle {
      anchors.fill: parent
      color: root.scrim
    }

    MouseArea {
      anchors.fill: parent
      onClicked: passwordInput.forceActiveFocus()
    }

    BorderSurface {
      id: card
      width: root.cardWidth
      height: root.cardHeight
      radius: root.cornerRadius
      anchors.centerIn: parent
      color: root.background
      borderSpec: root.borderSpec
      padding: root.contentMargin

      MouseArea { anchors.fill: parent; onClicked: passwordInput.forceActiveFocus() }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            root.cancel()
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.submit()
            event.accepted = true
          }
        }

        Row {
          anchors.fill: parent
          anchors.topMargin: card.contentTopInset
          anchors.rightMargin: card.contentRightInset
          anchors.bottomMargin: card.contentBottomInset
          anchors.leftMargin: card.contentLeftInset
          spacing: Style.space(14)

          Text {
            text: "\uf023"
            color: root.accent
            font.family: root.fontFamily
            font.pixelSize: Style.font.iconLarge
            width: Style.space(26)
            height: root.fieldHeight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
          }

          Item {
            width: parent.width - Style.space(40)
            height: root.fieldHeight

            TextInput {
              id: passwordInput
              anchors.fill: parent
              verticalAlignment: TextInput.AlignVCenter
              activeFocusOnPress: true
              clip: true
              selectionColor: Util.alpha(root.accent, 0.45)
              selectedTextColor: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.iconLarge
              echoMode: TextInput.Password
              passwordCharacter: "\u2022"
              color: root.foreground
              cursorVisible: activeFocus
              enabled: root.dialogVisible
              onAccepted: root.submit()
            }

            Text {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: root.askingForPin ? I18n.t("pinentry.enterPin") : I18n.t("polkit.enterPassword")
              color: root.foreground
              opacity: 0.36
              font.family: root.fontFamily
              font.pixelSize: Style.font.iconLarge
              elide: Text.ElideRight
              visible: passwordInput.text.length === 0
            }

            Rectangle {
              width: Math.max(1, Style.space(2))
              height: Style.space(24)
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              color: root.foreground
              visible: passwordInput.activeFocus && passwordInput.text.length === 0
            }

            MouseArea {
              anchors.fill: parent
              acceptedButtons: Qt.LeftButton
              onClicked: passwordInput.forceActiveFocus()
            }
          }
        }
      }
    }

    Rectangle {
      width: Math.min(messageText.implicitWidth + Style.space(24), panel.width - Style.gapsOut * 2)
      height: Style.space(28)
      anchors.horizontalCenter: card.horizontalCenter
      anchors.bottom: card.top
      anchors.bottomMargin: Style.space(10)
      radius: root.cornerRadius
      color: root.background
      visible: root.currentMessage.length > 0

      Text {
        id: messageText
        anchors.fill: parent
        anchors.leftMargin: Style.space(12)
        anchors.rightMargin: Style.space(12)
        textFormat: Text.PlainText
        text: root.currentMessage
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideMiddle
      }
    }
  }
}
