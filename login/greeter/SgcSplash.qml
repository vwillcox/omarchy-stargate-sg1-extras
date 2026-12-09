import QtQuick
import Quickshell
import Quickshell.Wayland

// One screen of the SGC login screen: the gate room (SgcScene.qml) with the
// dialling console over its ramp (SgcPanel.qml). The field works as Omarchy's
// login screen's does (default/splash/ui/Splash.qml, from which its key
// handling, pointer and layout toggle are taken unchanged): the eye inside
// the field's right edge (or Tab) shows the password instead of dots, Alt+F8
// shows it while held, the keyboard in the bottom-right corner (or Shift+Tab)
// switches the layout it is typed in, Escape clears it. greeter.qml is its
// `shell`, which all its screens share.
PanelWindow {
  id: window

  required property var shell
  property string titleFont: "monospace"
  property string monoFont: "monospace"
  readonly property Password password: shell.password
  readonly property Layouts layouts: shell.layouts
  readonly property var dialer: shell.dialer

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  // greeter.lua holds the boot splash's last frame until a window of this
  // name is up and opaque.
  WlrLayershell.namespace: "omarchy-splash"
  color: "#070B10"

  // No cursor until the pointer moves while the field is up, for the eye;
  // the compositor hides it again once it rests or a key is typed.
  MouseArea {
    id: pointer

    property point last: Qt.point(NaN, NaN)
    property bool moved: false

    anchors.fill: parent
    acceptedButtons: Qt.NoButton
    hoverEnabled: true
    cursorShape: fieldUp && moved ? Qt.ArrowCursor : Qt.BlankCursor
    onPositionChanged: mouse => {
      if (window.fieldUp && !isNaN(last.x) && (mouse.x !== last.x || mouse.y !== last.y)) moved = true
      last = Qt.point(mouse.x, mouse.y)
    }
    onMovedChanged: if (moved) window.shell.showPointer()
  }

  readonly property bool fieldUp: window.shell.phase === "password"
  onFieldUpChanged: if (!fieldUp) {
    pointer.moved = false
    window.reveal(false)
  }

  function reveal(shown, held) {
    password.revealHeld = !!held && shown && fieldUp
    password.revealed = shown && fieldUp
  }

  SgcScene {
    anchors.fill: parent
    z: -1
    assets: window.shell.assets
    lit: window.dialer.lit
    encoding: window.dialer.encoding
    alarm: window.dialer.alarm
    prepared: true
    wormhole: window.dialer.wormhole
    onWormholeEstablished: window.dialer.opened()
  }

  SgcPanel {
    id: panel
    anchors.horizontalCenter: parent.horizontalCenter
    y: parent.height - height - Math.max(36, parent.height * 0.055)
    width: Math.min(600, parent.width - 48)
    titleFont: window.titleFont
    monoFont: window.monoFont
    opacity: window.dialer.phase === "open" ? 0 : 1
    Behavior on opacity { NumberAnimation { duration: 300 } }

    subtitle: "AUTHORISATION" + (window.shell.user ? " · " + window.shell.user.toUpperCase() : "")
    status: window.dialer.status
    tone: window.dialer.tone
    lit: window.dialer.lit
    encoding: window.dialer.encoding

    SgcField {
      id: field
      active: window.fieldUp
      failed: window.password.failed

      readonly property color ink: window.password.failed ? "#E0453A" : "#FFD27A"
      // Where the dots or the shown password stop, before the eye.
      readonly property real contentEnd: width - eye.anchors.rightMargin - eye.width - 10

      Lock {
        id: padlock
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        height: 18
        color: window.password.failed ? "#E0453A" : "#3FA0FF"
        cutout: Qt.rgba(0.008, 0.016, 0.024, 1)
      }

      Eye {
        id: eye
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        height: 13
        visible: window.fieldUp
        color: "#7F93A8"
        cutout: Qt.rgba(0.008, 0.016, 0.024, 1)
        crossed: !window.password.revealed

        MouseArea {
          anchors.fill: parent
          anchors.margins: -8
          onClicked: window.reveal(!window.password.revealed)
        }
      }

      // The shown password, its end in view once it outgrows the field.
      Item {
        x: padlock.x + padlock.width + 16
        width: field.contentEnd - x
        height: parent.height
        clip: true
        visible: window.password.revealed

        Text {
          x: Math.min(0, parent.width - width)
          anchors.verticalCenter: parent.verticalCenter
          text: window.password.text
          textFormat: Text.PlainText
          font.family: window.monoFont
          font.pixelSize: 20
          color: field.ink
        }
      }

      Repeater {
        // As many as fit.
        model: window.password.revealed ? 0 : Math.max(0, Math.min(Math.floor((field.contentEnd - padlock.width - 40) / 15) + 1, [...window.password.text].length))

        Rectangle {
          required property int index
          x: padlock.x + padlock.width + 18 + index * 15
          y: (field.height - height) / 2
          width: 8
          height: 8
          radius: 4
          color: field.ink
        }
      }

      Text {
        anchors.centerIn: parent
        visible: window.password.text.length === 0 && !window.password.revealed
        text: !window.fieldUp ? "VERIFYING IDC" : window.password.failed ? "IDC REJECTED" : "IDC"
        textFormat: Text.PlainText
        color: window.password.failed ? "#E0453A" : "#4A5A6B"
        font.family: window.monoFont
        font.pixelSize: 16
        font.letterSpacing: 4
      }
    }
  }

  // The layout the password is typed in, while there is another to switch to,
  // which a click, tap or Shift+Tab does.
  Item {
    id: layoutIndicator
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    anchors.margins: 32
    width: toggle.width
    height: toggle.height
    visible: window.fieldUp && window.layouts.count > 1

    property color tint: "#BFE3FF"

    ColorAnimation {
      id: layoutFlash
      target: layoutIndicator
      property: "tint"
      from: "#FF8A1E"
      to: "#BFE3FF"
      duration: 450
      easing.type: Easing.OutQuad
    }

    Connections {
      target: window.layouts
      function onIndexChanged() {
        if (window.fieldUp) layoutFlash.restart()
      }
    }

    Row {
      id: toggle
      spacing: 10

      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: window.layouts.label
        textFormat: Text.PlainText
        font.family: window.monoFont
        font.pixelSize: 16
        color: layoutIndicator.tint
      }

      Keyboard {
        anchors.verticalCenter: parent.verticalCenter
        height: 14
        color: layoutIndicator.tint
      }
    }

    MouseArea {
      anchors.fill: parent
      anchors.margins: -8
      onClicked: {
        window.layouts.next()
        window.password.touchReveal()
      }
    }
  }

  // Keys arrive through an invisible TextInput rather than a plain Item
  // because Qt runs dead-key compose only for an item that takes an input
  // method; composed text lands in `text`. Every key event is handled here,
  // so the TextInput never edits on its own. (Omarchy's Splash.qml, as is.)
  TextInput {
    width: 1
    height: 1
    opacity: 0
    focus: true
    echoMode: TextInput.Password

    onTextChanged: {
      if (text === "") return
      window.password.append(text)
      text = ""
    }

    Keys.onReleased: event => {
      if (event.key === Qt.Key_F8 && !event.isAutoRepeat && window.password.revealHeld) {
        window.reveal(false)
      }
    }
    Keys.onPressed: event => {
      event.accepted = true
      const action = window.password.actionForKey(
        event.key, event.modifiers, event.text, event.isAutoRepeat,
        window.fieldUp, window.layouts.count
      )
      if (action === "toggleReveal") {
        window.reveal(!window.password.revealed)
      } else if (action === "nextLayout") {
        window.layouts.next()
        window.password.touchReveal()
      } else if (action === "reveal") {
        window.reveal(true, true)
      } else if (action === "dismiss") {
        window.shell.dismiss()
      } else if (action === "submit") {
        window.shell.submit()
      } else if (action === "removeLast") {
        window.password.removeLast()
      } else if (action === "clear") {
        window.password.clear()
      } else if (action === "append") {
        window.password.append(event.text)
      }
    }
  }
}
