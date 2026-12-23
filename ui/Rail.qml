import QtQuick
import qs.Commons

Item {
  id: rail
  required property Tokens theme
  property real value
  property real maximum: 1
  property real step: 0.05
  property real preview: 0
  readonly property real live: pointer.pressed ? preview : value
  readonly property real ratio: Math.min(1, Math.max(0, live / (maximum || 1)))
  readonly property bool hovered: pointer.containsMouse
  readonly property real cursorX: Math.min(width, Math.max(0,pointer.mouseX))
  signal started()
  signal moved(real next)
  signal committed(real next)
  property bool continuous: false
  implicitHeight: Style.space(20)
  activeFocusOnTab: enabled
  Accessible.role: Accessible.Slider
  Accessible.description: Math.round(live*100)+"%"
  Accessible.onIncreaseAction: adjust(value + step)
  Accessible.onDecreaseAction: adjust(value - step)
  function adjust(next) {
    started()
    committed(Math.min(maximum, Math.max(0, next)))
  }
  Keys.onPressed: e => {
    if (e.modifiers) return
    if (e.key === Qt.Key_Left) adjust(value - step)
    else if (e.key === Qt.Key_Right) adjust(value + step)
    else if (e.key === Qt.Key_Home) adjust(0)
    else if (e.key === Qt.Key_End) adjust(maximum)
    else return
    e.accepted = true
  }
  Rectangle {
    anchors.fill: parent
    color: "transparent"
    border.color: rail.theme.accent
    border.width: rail.activeFocus ? 1 : 0
    radius: 4
  }
  Rectangle {
    width: parent.width
    height: Style.space(4)
    anchors.verticalCenter: parent.verticalCenter
    color: rail.theme.line
    Rectangle { width: parent.width * rail.ratio; height: parent.height; color: rail.theme.accent }
  }
  Rectangle {
    width: Style.space(10)
    height: width
    x: (rail.width - width) * rail.ratio
    anchors.verticalCenter: parent.verticalCenter
    radius: width/2
    color: rail.theme.accent
    visible: rail.enabled
  }
  MouseArea {
    id: pointer
    preventStealing: true
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    function update(x) {
      rail.preview = rail.maximum * Math.min(width,Math.max(0,x)) / Math.max(1, width)
      if (rail.continuous) rail.moved(rail.preview)
    }
    onPressed: event => { rail.started(); update(event.x) }
    onPositionChanged: event => { if (pressed) update(event.x) }
    onReleased: rail.committed(rail.preview)
  }
}
