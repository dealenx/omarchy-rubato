pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell.Services.Mpris
import qs.Commons

Item {
  id: row
  implicitWidth: buttons.implicitWidth
  required property Tokens theme
  required property var strings
  readonly property var service: theme.service
  readonly property var session: service?.current
  readonly property var player: session?.player
  property bool bar: false
  property bool compact: false
  property int spacing: Style.space(bar ? 3 : theme.nativeStyle ? 7 : 15)
  component Action: ActionButton {
    id: control
    required property string action
    readonly property bool main: action === "playPause"
    property var target
    theme: row.theme
    enabled: !!row.service?.allowed(action)
    focusable: !row.bar
    visible: !row.bar || main || (!row.compact && enabled && action !== "shuffle" && action !== "repeat")
    width: row.bar ? Style.space(21) : main ? theme.button : Style.space(32)
    height: row.bar ? Math.min(row.height,Style.space(26)) : width
    anchors.verticalCenter: parent.verticalCenter
    radius: primary ? (theme.nativeStyle ? Style.space(2) : width/2) : Style.space(theme.nativeStyle ? 2 : 7)
    size: Style.space(row.bar ? 13 : main ? 19 : 18)
    marker: !row.bar
    primary: main && !row.bar
    hoverAccent: !main
    fill: primary ? (theme.minimal ? theme.fg : theme.accent) : selected ? theme.soft : "transparent"
    ink: primary ? theme.bg : (main && !row.compact) || selected ? theme.accent : action === "repeat" || action === "shuffle" ? theme.dim : theme.fg
    icon: main ? (row.session?.playing ? "pause" : "play") : action
    hint: row.strings.t(icon)
    onPressed: target = row.session
    onClicked: row.service?.dispatch(target,action)
  }
  RectangularShadow {
    x: centerButton.x
    y: centerButton.y
    width: centerButton.width
    height: centerButton.height
    visible: !row.bar && GraphicsInfo.api !== GraphicsInfo.Software
    radius: centerButton.radius
    color: "#11000000"
    blur: Style.space(12)
    offset: Qt.vector2d(0,Style.space(4))
    cached: true
    z: -1
  }
  Row {
    id: buttons
    spacing: row.spacing
    height: row.height
    Action { action: "shuffle"; selected: !!row.player?.shuffle }
    Action { action: "previous" }
    Action {
      id: centerButton
      action: "playPause"
    }
    Action { action: "next" }
    Action {
      action: "repeat"
      selected: !!row.player?.loopState
      hint: row.strings.t(row.player?.loopState === MprisLoopState.Track ? "repeatOne" : selected ? "repeatAll" : "repeat")
      Label {
        visible: row.player?.loopState === MprisLoopState.Track
        anchors.centerIn: parent
        text: "1"
        font.pixelSize: Style.space(8)
        color: row.theme.accent
      }
    }
  }
}
