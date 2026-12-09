import QtQuick
import QtQuick.Shapes
import Quickshell.Io

// The gate room behind the SGC lock and login screens, cut from the theme's
// gate loop by tools/build_sgc_login_assets.py: the room with the gate dark,
// a lit cut of each chevron laid over it where it sits, the two red alarm
// lamps, and the kawoosh clip. Everything sits on a plate the size of the
// video, scaled to cover the screen as the wallpaper does, so the cuts line
// up with the room on any screen shape.
Item {
  id: scene

  // The folder holding scene.json and the pictures (a path, not a URL).
  required property string assets
  // Chevrons 1..lit are lit, in dialling order.
  property int lit: 0
  // The next chevron flickers while it is being encoded.
  property bool encoding: false
  // The alarm lamps flash.
  property bool alarm: false
  // The kawoosh clip is loaded, ready to play (only where a lock or login
  // can actually open the gate, so an idle preview holds no video decoder).
  property bool prepared: false
  // Plays the kawoosh; wormholeEstablished follows once it has, or at once
  // when the clip can't play, so nothing ever waits on the picture.
  property bool wormhole: false
  signal wormholeEstablished()

  clip: true

  readonly property var layout: {
    try {
      return JSON.parse(sceneFile.text())
    } catch (e) {
      return { width: 3440, height: 1440, chevrons: [], lamps: [], kawoosh: { durationMs: 0 } }
    }
  }
  readonly property real plateScale: Math.max(width / layout.width, height / layout.height)

  FileView {
    id: sceneFile
    path: scene.assets + "/scene.json"
    blockLoading: true
    printErrors: false
  }

  // Flicker for the chevron being encoded, and the alarm's flash.
  property real encodingLevel: 0
  SequentialAnimation on encodingLevel {
    running: scene.encoding
    loops: Animation.Infinite
    NumberAnimation { to: 0.75; duration: 220; easing.type: Easing.OutQuad }
    NumberAnimation { to: 0.2; duration: 320; easing.type: Easing.InQuad }
    onStopped: scene.encodingLevel = 0
  }

  property real alarmLevel: 0
  SequentialAnimation on alarmLevel {
    running: scene.alarm
    loops: Animation.Infinite
    NumberAnimation { to: 1; duration: 140; easing.type: Easing.OutQuad }
    PauseAnimation { duration: 230 }
    NumberAnimation { to: 0; duration: 330; easing.type: Easing.InQuad }
    PauseAnimation { duration: 180 }
    onStopped: scene.alarmLevel = 0
  }

  Item {
    id: plate
    width: scene.layout.width
    height: scene.layout.height
    x: (scene.width - width * scene.plateScale) / 2
    y: (scene.height - height * scene.plateScale) / 2
    scale: scene.plateScale
    transformOrigin: Item.TopLeft

    // Decoded before the first frame, so the screen never shows without it.
    Image {
      anchors.fill: parent
      source: "file://" + scene.assets + "/gate-idle.webp"
      asynchronous: false
      cache: true
      smooth: true
    }

    Repeater {
      model: scene.layout.chevrons

      Image {
        required property var modelData
        readonly property bool on: modelData.n <= scene.lit
        readonly property bool next: scene.encoding && modelData.n === scene.lit + 1

        x: modelData.x
        y: modelData.y
        width: modelData.size
        height: modelData.size
        source: "file://" + scene.assets + "/chevron-" + modelData.n + ".webp"
        cache: true
        smooth: true
        opacity: on ? 1 : next ? scene.encodingLevel : 0
        Behavior on opacity {
          enabled: !next
          NumberAnimation { duration: 140; easing.type: Easing.OutQuad }
        }
      }
    }

    Repeater {
      model: scene.layout.lamps

      Shape {
        required property var modelData
        readonly property real r: Math.max(90, modelData.radius * 9)

        x: modelData.x - r
        y: modelData.y - r
        width: 2 * r
        height: 2 * r
        opacity: scene.alarmLevel
        visible: opacity > 0
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
          strokeColor: "transparent"
          fillGradient: RadialGradient {
            centerX: r; centerY: r; centerRadius: r
            focalX: r; focalY: r
            GradientStop { position: 0.0; color: Qt.rgba(1, 0.32, 0.26, 1) }
            GradientStop { position: 0.08; color: Qt.rgba(1, 0.2, 0.15, 0.85) }
            GradientStop { position: 0.35; color: Qt.rgba(0.95, 0.12, 0.08, 0.3) }
            GradientStop { position: 1.0; color: Qt.rgba(0.9, 0.05, 0.05, 0) }
          }
          PathAngleArc { centerX: r; centerY: r; radiusX: r; radiusY: r; startAngle: 0; sweepAngle: 360 }
        }
      }
    }

    Loader {
      id: kawoosh
      anchors.fill: parent
      active: scene.prepared && (scene.layout.kawoosh.durationMs || 0) > 0
      source: "SgcKawoosh.qml"
      onStatusChanged: if (status === Loader.Error && scene.wormhole) scene.wormholeEstablished()
      onLoaded: {
        item.source = "file://" + scene.assets + "/" + scene.layout.kawoosh.source
        if (scene.layout.kawoosh.hold)
          item.holdSource = "file://" + scene.assets + "/" + scene.layout.kawoosh.hold
        item.durationMs = scene.layout.kawoosh.durationMs
        item.finished.connect(scene.wormholeEstablished)
        item.play = Qt.binding(() => scene.wormhole)
      }
    }
  }

  // The whole room reddens with the lamps.
  Rectangle {
    anchors.fill: parent
    color: "#ff2a1a"
    opacity: scene.alarmLevel * 0.09
    visible: opacity > 0
  }

  // No clip (not prepared, failed to load): the gate counts as open at once,
  // after a moment with every chevron lit.
  Timer {
    running: scene.wormhole && kawoosh.status !== Loader.Ready
    interval: 450
    onTriggered: scene.wormholeEstablished()
  }
}
