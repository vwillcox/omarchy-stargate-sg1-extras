import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// The SGC startup cover: what shows after the SGC login screen while the
// desktop starts, in place of Omarchy's own (shell/startup-cover.qml, the
// theme background with the Omarchy logo and a bar). The login screen ends on
// the open gate; this picks up there: the gate room with the event horizon
// rippling, and the dialling console reporting the trip. When the desktop is
// ready, the view walks into the event horizon, flashes, and the desktop is
// there.
//
// It speaks the stock cover's protocol, so the shell can't tell them apart:
// it listens on the same socket, fades out and quits on "reveal" (the quit
// tells the shell the reveal is over), and goes on its own after 10 seconds
// whatever the shell does. Its window is the same opaque overlay layer the
// stock cover's is, by the same name, which Hyprland's startup hold waits for.
//
// It imports nothing of the shell's, so it loads at once and keeps loading
// whatever Omarchy changes there. start-cover runs Omarchy's own cover if
// this fails to load.
ShellRoot {
  id: root

  readonly property string user: (Quickshell.env("USER") || "").toUpperCase()
  // For testing: SGC_COVER_SLOW=10 runs the reveal ten times slower.
  readonly property real slow: Math.max(1, Number(Quickshell.env("SGC_COVER_SLOW")) || 1)

  readonly property var layout: {
    try {
      return JSON.parse(sceneFile.text())
    } catch (e) {
      return null
    }
  }
  readonly property var horizon: layout && layout.horizon ? layout.horizon : null

  FileView {
    id: sceneFile
    path: Quickshell.shellDir + "/scene.json"
    blockLoading: true
    printErrors: false
  }

  // Hyprland's animations off: no walk into the gate, only the fade, as the
  // shell itself does (Style.reduceMotion).
  property bool reduceMotion: false
  Process {
    running: true
    command: ["hyprctl", "getoption", "animations:enabled", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const option = JSON.parse(text)
          if (option.int === 0 || option.bool === false) root.reduceMotion = true
        } catch (e) {}
      }
    }
  }

  // Fake progress, as the stock cover's: nothing reports how far startup has
  // got. It picks up within half a second and slows as it nears 95%, which
  // only the reveal passes.
  readonly property real fakeProgress: {
    const t = clock.elapsedTime / 0.5
    return 0.95 * (1 - (1 + t) * Math.exp(-t))
  }
  property real finish: 0
  readonly property real progress: fakeProgress + (1 - fakeProgress) * finish

  FrameAnimation {
    id: clock
    running: true
  }

  // fadeIn: the room comes up out of the dark the login screen left.
  // drift: walking slowly up the ramp while the desktop starts.
  // push: the walk into the event horizon (0 to 1), at the reveal.
  // flash: the white of the wormhole's far end.
  property real fadeIn: 0
  property real drift: 0
  property real push: 0
  property real flash: 0
  property real hud: 0
  property real coverOpacity: 1

  NumberAnimation on fadeIn {
    from: 0; to: 1
    duration: 380
    easing.type: Easing.OutQuad
  }
  NumberAnimation on hud {
    from: 0; to: 1
    duration: 420
    easing.type: Easing.OutQuad
  }
  NumberAnimation on drift {
    running: !root.reduceMotion
    from: 0; to: 1
    duration: 9000
    easing.type: Easing.OutSine
  }

  property bool revealing: false
  function reveal() {
    if (revealing) return
    revealing = true
    if (reduceMotion) plainReveal.start()
    else gateReveal.start()
  }

  // The bar fills, the console goes, the view runs into the event horizon and
  // whites out; then the white fades off the desktop.
  SequentialAnimation {
    id: gateReveal

    NumberAnimation { target: root; property: "finish"; to: 1; duration: 180 * root.slow; easing.type: Easing.OutQuad }
    ParallelAnimation {
      NumberAnimation { target: root; property: "hud"; to: 0; duration: 220 * root.slow; easing.type: Easing.OutQuad }
      NumberAnimation { target: root; property: "push"; to: 1; duration: 640 * root.slow; easing.type: Easing.InCubic }
      SequentialAnimation {
        PauseAnimation { duration: 440 * root.slow }
        NumberAnimation { target: root; property: "flash"; to: 1; duration: 200 * root.slow; easing.type: Easing.InQuad }
      }
    }
    NumberAnimation { target: root; property: "coverOpacity"; to: 0; duration: 520 * root.slow; easing.type: Easing.OutCubic }
    ScriptAction { script: Qt.quit() }
  }

  SequentialAnimation {
    id: plainReveal

    NumberAnimation { target: root; property: "finish"; to: 1; duration: 0 }
    NumberAnimation { target: root; property: "coverOpacity"; to: 0; duration: 420 * root.slow; easing.type: Easing.OutCubic }
    ScriptAction { script: Qt.quit() }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: cover

      required property var modelData

      screen: modelData
      color: "transparent"
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      // The stock cover's name, which Hyprland's startup hold waits for
      // (misc.startup_hold_layer in Omarchy's looknfeel.lua).
      WlrLayershell.namespace: "omarchy-background"

      // No pointer over the cover, and no clicks through to the desktop.
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        cursorShape: Qt.BlankCursor
      }

      Component.onCompleted: {
        if ("cursorShape" in WlrLayershell) WlrLayershell.cursorShape = Qt.BlankCursor
      }

      Rectangle {
        id: frame
        anchors.fill: parent
        color: "#000000"
        opacity: root.coverOpacity
        clip: true

        // The gate room on a plate the size of the video, scaled to cover the
        // screen as the wallpaper and the login screen do, so it lines up
        // with the login screen's last picture.
        readonly property real plateWidth: root.layout ? root.layout.width : 3440
        readonly property real plateHeight: root.layout ? root.layout.height : 1440
        readonly property real plateScale: Math.max(width / plateWidth, height / plateHeight)
        readonly property real gateX: (width - plateWidth * plateScale) / 2 + (root.horizon ? root.horizon.x : plateWidth / 2) * plateScale
        readonly property real gateY: (height - plateHeight * plateScale) / 2 + (root.horizon ? root.horizon.y : plateHeight / 2) * plateScale
        // How far the walk in has to go for the event horizon to fill the
        // screen, corner to corner, with a margin.
        readonly property real horizonOnScreen: (root.horizon ? root.horizon.radius : 360) * plateScale
        readonly property real farthestCorner: Math.max(
          Math.hypot(gateX, gateY), Math.hypot(width - gateX, gateY),
          Math.hypot(gateX, height - gateY), Math.hypot(width - gateX, height - gateY))
        readonly property real driftScale: 1 + 0.045 * root.drift
        readonly property real pushTarget: Math.max(2, 1.12 * farthestCorner / (horizonOnScreen * driftScale))
        readonly property real cameraScale: driftScale * (1 + (pushTarget - 1) * root.push)

        Item {
          id: camera
          anchors.fill: parent
          opacity: root.fadeIn

          transform: Scale {
            origin.x: frame.gateX
            origin.y: frame.gateY
            xScale: frame.cameraScale
            yScale: frame.cameraScale
          }

          Item {
            id: plate
            width: frame.plateWidth
            height: frame.plateHeight
            x: (frame.width - width * frame.plateScale) / 2
            y: (frame.height - height * frame.plateScale) / 2
            scale: frame.plateScale
            transformOrigin: Item.TopLeft

            Image {
              anchors.fill: parent
              source: Qt.resolvedUrl("gate-open.webp")
              asynchronous: false
              cache: true
              smooth: true
            }

            // The water moves: two copies of the event horizon turning slowly
            // against each other over the still, breathing a little.
            Item {
              id: water
              visible: !!root.horizon
              readonly property real r: root.horizon ? root.horizon.radius : 0
              x: (root.horizon ? root.horizon.x : 0) - r
              y: (root.horizon ? root.horizon.y : 0) - r
              width: 2 * r
              height: 2 * r

              property real breathe: 0
              SequentialAnimation on breathe {
                running: !root.reduceMotion
                loops: Animation.Infinite
                NumberAnimation { to: 1; duration: 1700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: 1700; easing.type: Easing.InOutSine }
              }

              Image {
                anchors.fill: parent
                source: Qt.resolvedUrl("puddle.webp")
                asynchronous: false
                smooth: true
                opacity: 0.55
                scale: 1.0 + 0.012 * water.breathe
                RotationAnimation on rotation {
                  running: !root.reduceMotion
                  from: 0; to: 360
                  duration: 48000
                  loops: Animation.Infinite
                }
              }

              Image {
                anchors.fill: parent
                source: Qt.resolvedUrl("puddle.webp")
                asynchronous: false
                smooth: true
                opacity: 0.35
                scale: 1.012 - 0.012 * water.breathe
                RotationAnimation on rotation {
                  running: !root.reduceMotion
                  from: 497; to: 137
                  duration: 63000
                  loops: Animation.Infinite
                }
              }

              // The still's own lower part, railings and all, back in front.
              Image {
                anchors.fill: parent
                source: Qt.resolvedUrl("front.webp")
                asynchronous: false
                smooth: true
              }

              // The event horizon's light on the ring around it, pulsing with
              // the water.
              Shape {
                id: glow
                readonly property real g: water.r * 1.35
                x: water.r - g
                y: water.r - g
                width: 2 * g
                height: 2 * g
                preferredRendererType: Shape.CurveRenderer
                opacity: (0.75 + 0.25 * water.breathe) * (1 - root.push)

                ShapePath {
                  strokeColor: "transparent"
                  fillGradient: RadialGradient {
                    centerX: glow.g; centerY: glow.g; centerRadius: glow.g
                    focalX: glow.g; focalY: glow.g
                    GradientStop { position: 0.0; color: Qt.rgba(0.6, 0.85, 1, 0) }
                    GradientStop { position: 0.62; color: Qt.rgba(0.6, 0.85, 1, 0) }
                    GradientStop { position: 0.74; color: Qt.rgba(0.6, 0.85, 1, 0.22) }
                    GradientStop { position: 1.0; color: Qt.rgba(0.6, 0.85, 1, 0) }
                  }
                  PathAngleArc { centerX: glow.g; centerY: glow.g; radiusX: glow.g; radiusY: glow.g; startAngle: 0; sweepAngle: 360 }
                }
              }
            }
          }

          // Streaks of the room rushing past on the way in: copies of the
          // still, each a little larger, that only show while moving.
          Repeater {
            model: 3

            Image {
              required property int index
              // Where the plate shows, at its scale.
              x: plate.x
              y: plate.y
              width: plate.width * frame.plateScale
              height: plate.height * frame.plateScale
              source: Qt.resolvedUrl("gate-open.webp")
              asynchronous: false
              smooth: true
              visible: opacity > 0.01
              opacity: Math.sin(Math.PI * root.push) * (0.34 - 0.08 * index)
              transform: Scale {
                origin.x: frame.gateX - plate.x
                origin.y: frame.gateY - plate.y
                xScale: 1 + 0.07 * (index + 1) * root.push
                yScale: 1 + 0.07 * (index + 1) * root.push
              }
            }
          }
        }

        // The dialling console where the login screen's stood, reporting the
        // trip.
        SgcPanel {
          id: panel
          anchors.horizontalCenter: parent.horizontalCenter
          y: parent.height - height - Math.max(36, parent.height * 0.055)
          width: Math.min(600, parent.width - 48)
          titleFont: "Michroma"
          monoFont: "Share Tech Mono"
          opacity: root.hud * root.fadeIn
          visible: opacity > 0
          subtitle: "OFFWORLD TRAVEL" + (root.user ? " · " + root.user : "")
          status: root.progress >= 0.999 ? "ARRIVING" : "WORMHOLE ESTABLISHED"
          tone: "open"
          lit: 7

          Item {
            width: parent.width
            height: 22

            Text {
              id: transit
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              text: "IN TRANSIT"
              textFormat: Text.PlainText
              font.family: "Share Tech Mono"
              font.pixelSize: 13
              font.letterSpacing: 2
              color: panel.dim
            }

            Text {
              id: percent
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: Math.round(root.progress * 100) + "%"
              textFormat: Text.PlainText
              font.family: "Share Tech Mono"
              font.pixelSize: 15
              color: panel.orange
            }

            Rectangle {
              id: track
              anchors.left: transit.right
              anchors.leftMargin: 14
              anchors.right: percent.left
              anchors.rightMargin: 14
              anchors.verticalCenter: parent.verticalCenter
              height: 6
              color: panel.dark

              Rectangle {
                width: Math.max(1, parent.width * root.progress)
                height: parent.height
                gradient: Gradient {
                  orientation: Gradient.Horizontal
                  GradientStop { position: 0.0; color: Qt.alpha(panel.cyan, 0.55) }
                  GradientStop { position: 1.0; color: panel.cyan }
                }
              }
            }
          }
        }

        // The far end of the wormhole.
        Rectangle {
          anchors.fill: parent
          color: "#E6F4FF"
          opacity: root.flash
          visible: opacity > 0
        }
      }
    }
  }

  SocketServer {
    active: true
    path: Quickshell.env("XDG_RUNTIME_DIR") + "/hypr/" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") + "/startup-cover.sock"
    handler: Socket {
      parser: SplitParser {
        onRead: data => {
          if (data === "reveal") root.reveal()
        }
      }
    }
  }

  Timer {
    running: true
    interval: 10000 * root.slow
    onTriggered: root.reveal()
  }
}
