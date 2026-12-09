import QtQuick
import QtQuick.Shapes

// The dialling-computer console the SGC lock and login screens type into,
// over the gate room's ramp: a cut-corner panel framed in event-horizon blue
// as the SGC bar's panels are, the time, who it's for, the field (the
// screen's own, as this item's children), and the dialling computer's status
// with seven chevron pips.
Item {
  id: panel

  property string title: "STARGATE COMMAND"
  property string subtitle: ""
  property string status: ""
  // normal, error (klaxon red) or open (event-horizon cyan).
  property string tone: "normal"
  property int lit: 0
  property bool encoding: false
  property string titleFont: "Michroma"
  property string monoFont: "Share Tech Mono"
  // The field and anything else the screen puts in the console.
  default property alias content: slot.data

  readonly property color blue: "#3FA0FF"
  readonly property color amber: "#F2B33D"
  readonly property color orange: "#FF8A1E"
  readonly property color red: "#E0453A"
  readonly property color cyan: "#5CC8FF"
  readonly property color text: "#BFE3FF"
  readonly property color dim: "#7F93A8"
  readonly property color dark: "#2A3A4C"
  readonly property int pad: 22
  readonly property int cut: 16

  width: 600
  height: column.height + 2 * pad

  property date now: new Date()
  Timer {
    interval: 1000
    running: panel.visible
    repeat: true
    triggeredOnStart: true
    onTriggered: panel.now = new Date()
  }

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      fillColor: Qt.rgba(0.024, 0.039, 0.059, 0.9)
      strokeColor: panel.tone === "error" ? panel.red : Qt.alpha(panel.blue, 0.6)
      strokeWidth: 1.5
      joinStyle: ShapePath.MiterJoin
      startX: panel.cut; startY: 0
      PathLine { x: panel.width; y: 0 }
      PathLine { x: panel.width; y: panel.height - panel.cut }
      PathLine { x: panel.width - panel.cut; y: panel.height }
      PathLine { x: 0; y: panel.height }
      PathLine { x: 0; y: panel.cut }
      PathLine { x: panel.cut; y: 0 }
    }
  }

  // Amber ticks on the cut corners, as on the dialling computer's frames.
  Rectangle { x: 0; y: panel.cut + 6; width: 3; height: 22; color: panel.orange }
  Rectangle { x: panel.width - 3; y: panel.height - panel.cut - 28; width: 3; height: 22; color: panel.orange }

  Column {
    id: column
    x: panel.pad
    y: panel.pad
    width: panel.width - 2 * panel.pad
    spacing: 12

    Item {
      width: parent.width
      height: Math.max(title.height, clock.height)

      Text {
        id: title
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: panel.title
        textFormat: Text.PlainText
        font.family: panel.titleFont
        font.pixelSize: 15
        font.letterSpacing: 3
        color: panel.text
      }

      Text {
        id: clock
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: Qt.formatTime(panel.now, "HH:mm")
        textFormat: Text.PlainText
        font.family: panel.monoFont
        font.pixelSize: 22
        color: panel.orange
      }
    }

    Item {
      width: parent.width
      height: subtitle.height

      Text {
        id: subtitle
        anchors.left: parent.left
        width: parent.width - date.width - 16
        elide: Text.ElideRight
        text: panel.subtitle
        textFormat: Text.PlainText
        font.family: panel.monoFont
        font.pixelSize: 13
        font.letterSpacing: 2
        color: panel.dim
      }

      Text {
        id: date
        anchors.right: parent.right
        text: Qt.formatDate(panel.now, "ddd dd MMM").toUpperCase()
        textFormat: Text.PlainText
        font.family: panel.monoFont
        font.pixelSize: 13
        font.letterSpacing: 2
        color: panel.dim
      }
    }

    Rectangle {
      width: parent.width
      height: 1
      color: Qt.alpha(panel.blue, 0.35)
    }

    Item {
      id: slot
      width: parent.width
      height: childrenRect.height
    }

    Row {
      width: parent.width
      spacing: 14

      Row {
        id: pips
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        Repeater {
          model: 7

          Shape {
            required property int index
            readonly property bool on: index < panel.lit
            readonly property bool next: panel.encoding && index === panel.lit

            width: 12
            height: 9
            preferredRendererType: Shape.CurveRenderer
            opacity: next ? pipPulse.level : 1

            ShapePath {
              strokeColor: "transparent"
              fillColor: on ? (panel.tone === "error" ? panel.red : panel.orange) : next ? panel.amber : panel.dark
              startX: 0; startY: 0
              PathLine { x: 12; y: 0 }
              PathLine { x: 6; y: 9 }
              PathLine { x: 0; y: 0 }
            }
          }
        }
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - pips.width - parent.spacing
        elide: Text.ElideRight
        text: panel.status
        textFormat: Text.PlainText
        font.family: panel.monoFont
        font.pixelSize: 15
        font.letterSpacing: 2
        color: panel.tone === "error" ? panel.red : panel.tone === "open" ? panel.cyan : panel.amber
      }
    }
  }

  QtObject {
    id: pipPulse
    property real level: 1
    property SequentialAnimation pulse: SequentialAnimation {
      running: panel.encoding
      loops: Animation.Infinite
      NumberAnimation { target: pipPulse; property: "level"; to: 0.25; duration: 260 }
      NumberAnimation { target: pipPulse; property: "level"; to: 1; duration: 260 }
    }
  }
}
