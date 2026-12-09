import QtQuick
import Quickshell

// The SGC lock screen: the gate room from the theme's loop (SgcScene.qml)
// with a dialling console over the ramp (SgcPanel.qml). Typing lights the
// chevrons; Enter dials while PAM checks the password. A right one locks
// chevron seven and opens the wormhole, and Service.qml lets the lock go on
// dialComplete (or after a few seconds whatever this view does). A wrong one
// won't lock and the gate room's alarm lamps flash.
//
// A drop-in for the stock lock's LockView.qml: Service.qml binds the same
// properties and handlers, plus `unlocking` and `onDialComplete` that
// tools/patch_sgc_lock.py adds. The password field keeps the stock field's
// behaviour: auto-repeat dropped but for erasing, Escape or Ctrl+U clears,
// focus taken back after a VT switch, and a shake on a wrong password.
Item {
  id: root

  // The stock view's interface. The wallpaper properties are kept so the
  // service's bindings resolve; the gate room takes the wallpaper's place.
  property string backgroundPath: ""
  property string videoPosterPath: ""
  property int backgroundVersion: 0
  property string backgroundVersionPrefix: "v"
  property size wallpaperDecodeSize: Qt.size(0, 0)
  property bool fingerprintConfigured: false
  property bool fingerprintUnavailable: false
  property bool authenticatingPassword: false
  property string failureMessage: ""
  property int failedAttempts: 0
  property bool inputEnabled: true
  property bool loadBackground: true
  property string passwordText: ""
  property bool syncingPasswordText: false
  property bool viewReady: false
  // The password was right (or a finger was): open the gate.
  property bool unlocking: false

  signal submitPassword(string password)
  signal passwordTextEdited(string password)
  signal clearFailureRequested()
  signal wakeRequested()
  // The wormhole is established: the lock may let go.
  signal dialComplete()

  readonly property string assets: decodeURIComponent(Qt.resolvedUrl("assets").toString().replace(/^file:\/\//, ""))
  readonly property string userName: Quickshell.env("USER") || Quickshell.env("LOGNAME") || ""
  readonly property bool errorState: failureMessage.length > 0
  readonly property bool showPasswordCursor: inputEnabled && !authenticatingPassword && !errorState

  function forcePasswordFocus() {
    passwordInput.forceActiveFocus()
  }

  function clearPassword() {
    passwordTextEdited("")
  }

  // A held key has no business typing a password (waking a blanked display
  // can stall the compositor until its repeat floods the field); only
  // holding Backspace or Delete to clear stays useful.
  function dropsAutoRepeat(key) {
    return key !== Qt.Key_Backspace && key !== Qt.Key_Delete
  }

  function syncPasswordText() {
    if (passwordInput.text === passwordText) return
    syncingPasswordText = true
    passwordInput.text = passwordText
    syncingPasswordText = false
  }

  function restorePasswordFocus() {
    if (inputEnabled && passwordInput.enabled && !passwordInput.activeFocus) forcePasswordFocus()
  }

  onPasswordTextChanged: syncPasswordText()
  onAuthenticatingPasswordChanged: if (authenticatingPassword) dialer.dial()
  onUnlockingChanged: if (unlocking) dialer.lock()
  onFailedAttemptsChanged: {
    if (!viewReady) return
    if (failedAttempts > 0) {
      dialer.refuse()
      shakeAnimation.restart()
    } else {
      shakeAnimation.stop()
      shakeTransform.x = 0
    }
  }
  // A fresh lock starts with a dark gate.
  onInputEnabledChanged: {
    if (inputEnabled) {
      dialer.reset()
      Qt.callLater(forcePasswordFocus)
    }
  }

  // A VT switch (the NVIDIA driver forces one around every suspend) takes the
  // keyboard away and Qt drops the field's focus with it; take it back.
  Window.onActiveFocusItemChanged: Qt.callLater(restorePasswordFocus)
  Component.onCompleted: {
    viewReady = true
    syncPasswordText()
    if (inputEnabled) Qt.callLater(forcePasswordFocus)
  }

  SgcDialer {
    id: dialer
    typed: [...root.passwordText].length
    onEstablished: root.dialComplete()
  }

  Rectangle {
    anchors.fill: parent
    color: "#070B10"
  }

  SgcScene {
    anchors.fill: parent
    assets: root.assets
    lit: dialer.lit
    encoding: dialer.encoding
    alarm: dialer.alarm
    // Only a real lock can open the gate; the preview holds no video.
    prepared: root.inputEnabled || root.unlocking
    wormhole: dialer.wormhole
    onWormholeEstablished: dialer.opened()
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    onClicked: { root.wakeRequested(); root.forcePasswordFocus() }
    onPositionChanged: root.wakeRequested()
  }

  SgcPanel {
    id: panel
    anchors.horizontalCenter: parent.horizontalCenter
    y: parent.height - height - Math.max(36, parent.height * 0.055)
    width: Math.min(600, parent.width - 48)
    opacity: dialer.phase === "open" ? 0 : 1
    Behavior on opacity { NumberAnimation { duration: 300 } }

    subtitle: "TERMINAL LOCKED" + (root.userName ? " · " + root.userName.toUpperCase() : "")
    status: root.fingerprintConfigured && root.fingerprintUnavailable && dialer.phase === "idle" && dialer.typed === 0
      ? "FINGERPRINT READER UNAVAILABLE"
      : dialer.status
    tone: dialer.tone
    lit: dialer.lit
    encoding: dialer.encoding

    SgcField {
      id: field
      active: passwordInput.activeFocus
      failed: root.errorState

      transform: Translate {
        id: shakeTransform

        // A head shaking no: four swings that die down, 250ms in all.
        SequentialAnimation on x {
          id: shakeAnimation
          running: false
          NumberAnimation { to: -14; duration: 45; easing.type: Easing.OutQuad }
          NumberAnimation { to: 12; duration: 65; easing.type: Easing.InOutSine }
          NumberAnimation { to: -8; duration: 55; easing.type: Easing.InOutSine }
          NumberAnimation { to: 4; duration: 45; easing.type: Easing.InOutSine }
          NumberAnimation { to: 0; duration: 40; easing.type: Easing.OutQuad }
        }
      }

      TextInput {
        id: passwordInput
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20 + (root.fingerprintConfigured ? fingerprintHint.width + 12 : 0)
        verticalAlignment: TextInput.AlignVCenter
        horizontalAlignment: TextInput.AlignHCenter
        activeFocusOnPress: true
        clip: true
        enabled: root.inputEnabled && !root.authenticatingPassword
        readOnly: root.authenticatingPassword
        echoMode: TextInput.Password
        passwordCharacter: "●"
        passwordMaskDelay: 0
        color: "#FFD27A"
        selectionColor: "#173A5E"
        selectedTextColor: "#FFD27A"
        font.family: panel.monoFont
        font.pixelSize: 20
        font.letterSpacing: 5
        cursorVisible: activeFocus && root.showPasswordCursor && text.length > 0
        cursorDelegate: Rectangle {
          width: 2
          color: "#FFD27A"
          visible: passwordInput.cursorVisible
        }

        onTextChanged: {
          if (!root.syncingPasswordText) root.passwordTextEdited(text)
          if (text.length > 0) root.wakeRequested()
          if (text.length > 0 && root.errorState) root.clearFailureRequested()
        }

        onAccepted: {
          var submitted = root.passwordText
          root.passwordTextEdited("")
          if (submitted.length > 0) root.submitPassword(submitted)
        }

        Keys.onPressed: function(event) {
          root.wakeRequested()
          if (event.isAutoRepeat && root.dropsAutoRepeat(event.key)) {
            event.accepted = true
            return
          }
          if (event.key === Qt.Key_Escape || (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_U)) {
            root.passwordTextEdited("")
            event.accepted = true
          }
        }
      }

      Text {
        anchors.fill: passwordInput
        visible: passwordInput.text.length === 0
        text: root.authenticatingPassword ? "VERIFYING IDC"
          : root.errorState ? "IDC REJECTED · ATTEMPT " + root.failedAttempts
          : "IDC"
        textFormat: Text.PlainText
        color: root.errorState ? "#E0453A" : "#4A5A6B"
        font.family: panel.monoFont
        font.pixelSize: 16
        font.letterSpacing: 4
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
      }

      // The fingerprint hint where the stock lock draws its icon, in words.
      Text {
        id: fingerprintHint
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        visible: root.fingerprintConfigured
        text: root.fingerprintUnavailable ? "PRINT ✕" : "PRINT"
        textFormat: Text.PlainText
        color: root.fingerprintUnavailable ? "#E0453A" : "#7F93A8"
        font.family: panel.monoFont
        font.pixelSize: 13
        font.letterSpacing: 2
      }
    }
  }
}
