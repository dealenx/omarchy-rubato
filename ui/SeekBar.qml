import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import "../media/SessionModel.js" as Model

Column {
  id: root
  required property var service
  required property bool showing
  required property var strings
  readonly property var row: service?.current ?? null
  readonly property var player: row?.player ?? null
  readonly property real duration: Model.duration(player)
  readonly property bool sampling: showing && visible && !!row?.playing
  property color accent: Commons.Color.accent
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

  Ui.PanelSlider {
    id: slider
    width: parent.width
    maximum: root.duration
    step: root.service?.prefs.playback.seekStepSeconds ?? 10
    value: root.position
    enabled: !!root.service?.allowed("seek")
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Slider
    Accessible.name: root.strings.t("seek")
    fillColor: root.accent
    trackColor: Qt.alpha(Commons.Color.popups.text, 0.18)
    knobColor: activeFocus ? root.accent : Commons.Color.popups.text
    property var captured: null
    onDraggingChanged: if (dragging) captured = root.row
    onMoved: if (!dragging) captured = root.row
    onReleased: value => {
      if (root.showing) root.service?.dispatch(captured, "seek", value)
      captured = null
      liveValue = root.position
    }
    Keys.onLeftPressed: root.service.dispatch(root.row, "seek", value - step)
    Keys.onRightPressed: root.service.dispatch(root.row, "seek", value + step)
    Keys.onPressed: event => {
      if (event.key === Qt.Key_Home || event.key === Qt.Key_End)
        event.accepted = root.service.dispatch(root.row, "seek", event.key === Qt.Key_Home ? 0 : root.duration)
    }
  }
  Item {
    width: parent.width
    height: elapsed.implicitHeight
    Label { id: elapsed; text: Model.clock(slider.liveValue); opacity: 0.8 }
    Label { anchors.right: parent.right; text: "−" + Model.clock(root.duration - slider.liveValue); opacity: 0.8 }
  }
}
