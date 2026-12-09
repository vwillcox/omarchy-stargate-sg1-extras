import QtQuick

// The dialling computer behind the SGC lock and login screens. Typing lights
// a chevron a character, up to seven. Enter dials: the chevrons go dark and
// encode one to six while the password is checked, seven stays encoding
// until the answer. A right one locks it and opens the wormhole; a wrong one
// won't lock, and the alarm sounds until the chevrons fall dark again.
//
// The screen calls dial() as the check starts, lock() when it passes (or a
// fingerprint does, with no dial before it), refuse() when it fails, and
// opened() when the scene's kawoosh has played; `established` then tells it
// to let the user in.
Item {
  id: dialer

  visible: false

  // Characters typed so far.
  property int typed: 0
  // What appears in the status line before anything is typed.
  property string prompt: "ENTER IDC"

  // idle, dialling, locking (chevron seven locked), open (kawoosh), error.
  property string phase: "idle"
  property int encoded: 0
  property bool lockPending: false
  property bool errorShown: true
  signal established()

  readonly property var words: ["", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN"]

  readonly property int lit: phase === "idle" ? Math.min(typed, 7)
    : phase === "error" ? (errorShown ? encoded : 0)
    : phase === "dialling" ? encoded
    : 7
  readonly property bool encoding: phase === "dialling" && encoded < 7
  readonly property bool alarm: phase === "error"
  readonly property bool wormhole: phase === "open"
  readonly property string tone: phase === "error" ? "error" : phase === "open" ? "open" : "normal"
  readonly property string status: {
    switch (phase) {
    case "dialling":
      if (encoded === 0) return "DIALLING"
      if (encoded < 6 || lockPending) return "CHEVRON " + words[encoded] + " ENCODED"
      return "ENCODING CHEVRON SEVEN"
    case "locking":
      return "CHEVRON SEVEN LOCKED"
    case "open":
      return "WORMHOLE ESTABLISHED"
    case "error":
      return "CHEVRON SEVEN WILL NOT LOCK"
    default:
      if (typed === 0) return prompt
      if (typed < 7) return "CHEVRON " + words[typed] + " ENCODED"
      return "ADDRESS COMPLETE · ENTER TO DIAL"
    }
  }

  function dial() {
    if (phase === "dialling" || phase === "locking" || phase === "open") return
    stopAll()
    phase = "dialling"
    encoded = 0
    encodeTimer.interval = 110
    encodeTimer.restart()
  }

  function lock() {
    if (phase === "locking" || phase === "open") return
    if (phase !== "dialling") {
      stopAll()
      phase = "dialling"
      encoded = 0
    }
    lockPending = true
    encodeTimer.interval = 55
    if (encoded >= 6) lockSeven()
    else encodeTimer.restart()
  }

  function lockSeven() {
    encodeTimer.stop()
    lockPending = false
    encoded = 7
    phase = "locking"
    openTimer.restart()
  }

  function refuse() {
    if (phase === "locking" || phase === "open") return
    stopAll()
    phase = "error"
    errorBlink.restart()
    errorTimer.restart()
  }

  function opened() {
    if (phase === "open") established()
  }

  function reset() {
    stopAll()
    encoded = 0
    phase = "idle"
  }

  function stopAll() {
    encodeTimer.stop()
    openTimer.stop()
    errorTimer.stop()
    errorBlink.stop()
    lockPending = false
    errorShown = true
  }

  // Typing again ends the alarm.
  onTypedChanged: if (phase === "error" && typed > 0) reset()

  Timer {
    id: encodeTimer
    interval: 110
    repeat: true
    onTriggered: {
      if (dialer.encoded < 6) dialer.encoded += 1
      if (dialer.encoded >= 6) {
        stop()
        if (dialer.lockPending) dialer.lockSeven()
      }
    }
  }

  // Chevron seven locked; the vortex follows.
  Timer {
    id: openTimer
    interval: 380
    onTriggered: dialer.phase = "open"
  }

  Timer {
    id: errorTimer
    interval: 2900
    onTriggered: dialer.reset()
  }

  // The encoded chevrons stutter and fall dark.
  SequentialAnimation {
    id: errorBlink
    PropertyAction { target: dialer; property: "errorShown"; value: false }
    PauseAnimation { duration: 120 }
    PropertyAction { target: dialer; property: "errorShown"; value: true }
    PauseAnimation { duration: 120 }
    PropertyAction { target: dialer; property: "errorShown"; value: false }
    PauseAnimation { duration: 120 }
    PropertyAction { target: dialer; property: "errorShown"; value: true }
    PauseAnimation { duration: 260 }
    PropertyAction { target: dialer; property: "errorShown"; value: false }
  }
}
