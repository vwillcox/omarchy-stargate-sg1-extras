import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

// The SGC login screen: Omarchy's login screen (default/splash/ui/greeter.qml)
// with the gate room for a face. greetd runs it as the greeter user under
// Hyprland, for the one user its configuration names, and checks the password
// through PAM; this file's conversation with greetd is Omarchy's, line for
// line, but for when it launches the session: once the wormhole is
// established (or a few seconds after the password passed, whatever the
// picture does), not at once.
//
// Started by start-ui (see install-login-screen.sh) only while the
// stargate-sg1 theme's colours are the login screen's; otherwise, or if this
// fails to load, Omarchy's own login screen runs instead.
ShellRoot {
  id: root

  readonly property string user: Quickshell.env("OMARCHY_GREETER_USER") ?? ""
  // default/splash/login-session, which autologin starts too.
  readonly property var session: ["/usr/share/omarchy/default/splash/login-session"]
  readonly property string assets: Quickshell.env("SGC_LOGIN_ASSETS") || "/usr/local/share/omarchy-sgc-login/assets"
  readonly property string fonts: Quickshell.env("SGC_LOGIN_FONTS") || "/usr/local/share/omarchy-sgc-login/fonts"

  // password: the field. progress: while greetd checks it and starts the
  // session (the gate dials meanwhile).
  property string phase: "password"
  readonly property Password password: Password {
    editable: root.phase === "password"
  }
  property string pending: ""
  property bool launched: false

  // The layouts default/splash/greeter exported, which Hyprland switches
  // between on a click or Shift+Tab (SgcSplash.qml).
  readonly property Layouts layouts: Layouts {
    layout: Quickshell.env("OMARCHY_SPLASH_XKBLAYOUT") ?? ""
    variant: Quickshell.env("OMARCHY_SPLASH_XKBVARIANT") ?? ""
    onIndexChanged: {
      switchLayout.command = ["hyprctl", "switchxkblayout", "all", String(index)]
      switchLayout.running = true
    }
  }

  // switchxkblayout is a hyprctl command rather than a dispatcher. A click
  // while one runs has the latest start once it ends, so they land in order.
  Process {
    id: switchLayout
  }

  readonly property SgcDialer dialer: SgcDialer {
    typed: [...root.password.text].length
    onEstablished: root.launch()
  }

  // There is no console to fall back to here, as there is at boot.
  function dismiss() {
    password.clear()
  }

  function submit() {
    if (phase !== "password") return
    pending = password.take()
    phase = "progress"
    dialer.dial()
    Greetd.createSession(user)
  }

  // Hyprland hides its pointer (greeter.lua) until it has moved with the field
  // up (SgcSplash.qml); then it shows until it rests 3 seconds or a key is typed.
  function showPointer() {
    pointerOn.running = true
  }

  Process {
    id: pointerOn
    command: ["hyprctl", "eval", "hl.config({ cursor = { invisible = false } })"]
  }

  function refuse() {
    pending = ""
    password.failed = true
    phase = "password"
    dialer.refuse()
  }

  function launch() {
    if (launched) return
    launched = true
    launchDeadline.stop()
    Greetd.launch(root.session, [], true)
  }

  // Whatever the picture does, the session starts.
  Timer {
    id: launchDeadline
    interval: 4500
    onTriggered: root.launch()
  }

  Connections {
    target: Greetd

    function onAuthMessage(message, error, responseRequired, echoResponse) {
      if (!responseRequired) return
      // PAM asks for the password once. Anything it asks after that (a new
      // password for an expired one, say) has no answer here.
      if (root.pending === "") {
        Greetd.cancelSession()
        root.refuse()
        return
      }
      Greetd.respond(root.pending)
      root.pending = ""
    }

    function onReadyToLaunch() {
      root.dialer.lock()
      launchDeadline.restart()
    }

    function onAuthFailure(message) {
      root.refuse()
    }

    function onError(error) {
      console.warn("greetd:", error)
      root.refuse()
    }
  }

  FontLoader {
    id: titleFont
    source: "file://" + root.fonts + "/Michroma-Regular.ttf"
  }

  FontLoader {
    id: monoFont
    source: "file://" + root.fonts + "/ShareTechMono-Regular.ttf"
  }

  Variants {
    model: Quickshell.screens

    SgcSplash {
      required property var modelData
      screen: modelData
      shell: root
      titleFont: titleFont.status === FontLoader.Ready ? titleFont.name : "monospace"
      monoFont: monoFont.status === FontLoader.Ready ? monoFont.name : "monospace"
    }
  }
}
