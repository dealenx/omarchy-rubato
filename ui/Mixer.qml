pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui

Column {
  id: mixer
  required property var audio
  required property var strings
  width: parent.width
  spacing: Style.space(8)
  Label {
    width: parent.width
    text: mixer.audio?.output || mixer.strings.t("noOutput")
    font.bold: true
  }
  Label {
    width: parent.width
    visible: !streams.count
    text: mixer.strings.t("noStreams")
  }
  ListView {
    id: streams
    width: parent.width
    height: Math.min(4, count) * Style.space(68)
    clip: true
    model: mixer.audio?.streams ?? []
    delegate: Column {
      id: item
      required property var modelData
      readonly property var control: modelData.node?.audio
      height: Style.space(68)
      width: streams.width
      RowLayout {
        width: parent.width
        Ui.Button {
          iconText: item.control?.muted ? "󰖁" : "󰕾"
          tooltipText: mixer.strings.t(item.control?.muted ? "unmute" : "mute")
          focusable: true
          Accessible.name: tooltipText
          onClicked: mixer.audio.change(item.modelData, 0, true)
        }
        Label {
          Layout.fillWidth: true
          Layout.minimumWidth: 0
          text: item.modelData.label + " · " + item.modelData.id
          font.bold: mixer.audio.association(item.modelData) !== null
        }
        Label { text: Math.round((item.control?.volume ?? 0) * 100) + "%" }
      }
      Ui.PanelSlider {
        width: parent.width
        activeFocusOnTab: true
        Accessible.name: item.modelData.label
        value: item.control?.volume ?? 0
        fillColor: activeFocus ? Commons.Color.accent : Commons.Color.popups.text
        trackColor: Qt.alpha(Commons.Color.popups.text, 0.2)
        onMoved: v => mixer.audio.change(item.modelData, v, false)
        Keys.onLeftPressed: mixer.audio.change(item.modelData, value - 0.05, false)
        Keys.onRightPressed: mixer.audio.change(item.modelData, value + 0.05, false)
      }
    }
  }
}
