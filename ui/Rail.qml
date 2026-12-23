pragma ComponentBehavior: Bound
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
  readonly property bool engaged: hovered || activeFocus || pointer.pressed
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
    radius: rail.theme.corner(4)
  }
  // Fusion: a segmented meter. Bindings change only when a segment does.
  readonly property int segments: theme.fusion ? Math.max(1, Math.floor((width + Style.space(3)) / Style.space(7))) : 0
  readonly property int lit: Math.round(ratio * segments)
  Row {
    anchors.verticalCenter: parent.verticalCenter
    spacing: rail.segments > 1 ? (rail.width - rail.segments*Style.space(4)) / (rail.segments-1) : 0
    Repeater {
      model: rail.segments
      Rectangle {
        required property int index
        readonly property bool head: rail.enabled && index === Math.max(0, rail.lit-1)
        width: Style.space(4)
        height: Style.space(head ? 16 : 8)
        radius: Style.space(1.5)
        anchors.verticalCenter: parent?.verticalCenter
        color: index < rail.lit || head ? rail.theme.accent : rail.theme.line
      }
    }
  }
  Rectangle {
    visible: !rail.theme.fusion
    width: parent.width
    height: Style.space(rail.theme.minimal ? 2 : 4)
    radius: rail.theme.round ? height/2 : 0
    anchors.verticalCenter: parent.verticalCenter
    color: rail.theme.line
    Rectangle { width: parent.width * rail.ratio; height: parent.height; radius: parent.radius; color: rail.theme.accent }
  }
  // A slim upright handle. Minimal shows it only on hover or focus.
  Rectangle {
    width: Style.space(3)
    height: Style.space(14)
    x: (rail.width - width) * rail.ratio
    anchors.verticalCenter: parent.verticalCenter
    radius: rail.theme.round ? width/2 : 0
    color: rail.theme.accent
    visible: rail.enabled && !rail.theme.fusion
    opacity: !rail.theme.minimal || rail.engaged ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: rail.theme.feedback } }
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
