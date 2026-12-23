import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import "../media/SessionModel.js" as Model

Item {
  id: root
  required property var service
  required property bool showing
  required property var strings
  readonly property var row: service?.current ?? null
  readonly property var player: row?.player ?? null
  readonly property real duration: Model.duration(player)
  property bool inViewport: true
  readonly property bool sampling: showing && inViewport && visible && !!row?.playing
  required property Tokens theme
  implicitHeight: Style.space(39)
  property int tick: 0
  readonly property real position: samplePosition(tick)
  function samplePosition(sampleTick) {
    return duration ? Math.min(duration, Math.max(0, player.position || 0)) : 0
  }
  visible: duration > 0
  Timer {
    running: root.sampling
    repeat: true
    interval: 250
    onTriggered: root.tick++
  }

  Rail {
    id: slider
    width: parent.width
    theme: root.theme
    maximum: root.duration
    step: root.service?.prefs.playback.seekStepSeconds ?? 10
    value: root.position
    enabled: !!root.service?.allowed("seek")
    Accessible.name: root.strings.t("seek")
    Accessible.description: Model.clock(live)
    property var captured: null
    onStarted: captured = root.row
    onEnabledChanged: if (!enabled) captured = null
    onCommitted: next => {
      if (root.showing) root.service?.dispatch(captured, "seek", next)
      captured = null
    }
  }
  Label {
    font.family: root.theme.family
    y: Style.space(17)
    height: Style.space(22)
    color: root.theme.dim
    font.pixelSize: Style.space(11)
    text: Model.clock(slider.live)
  }
  ActionButton {
    theme: root.theme
    y: Style.space(17)
    height: Style.space(22)
    anchors.right: parent.right
    pad: 0
    ink: theme.dim
    textSize: Style.space(11)
    property bool remaining: root.service?.prefs.playback.remaining ?? true
    text: remaining ? "−" + Model.clock(root.duration-slider.live) : Model.clock(root.duration)
    hint: root.strings.t("remaining")
    onClicked: root.service.update("playback","remaining",!remaining)
  }
  Rectangle {
    visible: slider.hovered && slider.enabled
    color: root.theme.bg
    width: tip.implicitWidth + Style.space(12)
    height: tip.implicitHeight + Style.space(8)
    radius: root.theme.corner(4)
    y: -height
    x: Math.max(0, Math.min(parent.width-width, slider.cursorX-width/2))
    Label {
      font.family: root.theme.family
      id: tip
      font.pixelSize: Style.space(11)
      color: root.theme.fg
      anchors.centerIn: parent
      text: Model.clock(Math.round(root.duration * slider.cursorX / Math.max(1,slider.width)))
    }
  }
}
