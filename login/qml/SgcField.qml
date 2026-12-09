import QtQuick

// The password field's frame in the SGC console (SgcPanel.qml): dark glass
// in a thin event-horizon blue line, amber while it has the keyboard, klaxon
// red after a wrong password, with a short amber tick at either end. What
// goes in it is the screen's own, as this item's children.
Item {
  id: field

  property bool active: true
  property bool failed: false
  default property alias content: inner.data

  width: parent ? parent.width : 400
  height: 48

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(0.008, 0.016, 0.024, 0.92)
    border.width: 1
    border.color: field.failed ? "#E0453A" : field.active ? "#F2B33D" : Qt.rgba(0.247, 0.627, 1, 0.55)
  }

  Rectangle { x: 0; y: 10; width: 3; height: parent.height - 20; color: field.failed ? "#E0453A" : "#FF8A1E" }
  Rectangle { x: parent.width - 3; y: 10; width: 3; height: parent.height - 20; color: field.failed ? "#E0453A" : "#FF8A1E" }

  Item {
    id: inner
    anchors.fill: parent
  }
}
