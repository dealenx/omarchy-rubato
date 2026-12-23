pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons

Column {
  id: mixer
  required property var audio
  required property Tokens theme
  required property var strings
  width: parent.width
  RowLayout {
    width: parent.width
    height: Style.space(30)
    spacing: Style.space(8)
    Label {
      font.family: mixer.theme.family
      font.pixelSize: Style.space(14)
      font.bold: true
      color: mixer.theme.fg
      text: mixer.strings.t("mixer")
    }
    Label {
      Layout.fillWidth: true
      Layout.minimumWidth: 0
      horizontalAlignment: Text.AlignRight
      font.family: mixer.theme.family
      color: mixer.theme.dim
      text: mixer.audio?.output || mixer.strings.t("noOutput")
    }
    Glyph { name: "head"; ink: mixer.theme.dim; Layout.preferredWidth: Style.space(15); Layout.preferredHeight: Style.space(15) }
  }
  Label {
    width: parent.width
    visible: !streams.count
    font.family: mixer.theme.family
    color: mixer.theme.dim
    text: mixer.strings.t("noStreams")
  }
  ListView {
    id: streams
    width: parent.width
    height: Math.min(5,count)*Style.space(42)
    clip: true
    model: mixer.audio?.streams ?? []
    delegate: RowLayout {
      id: item
      required property var modelData
      readonly property var control: modelData.node?.audio
      readonly property string suffix: modelData.duplicate ? "#"+modelData.number : ""
      readonly property string title: modelData.label + (suffix ? " "+suffix : "")
      height: Style.space(42)
      width: streams.width
      spacing: Style.space(mixer.theme.nativeStyle ? 4 : 6)
      ActionButton {
        theme: mixer.theme
        icon: item.control?.muted ? "silent" : "sound"
        ink: item.control?.muted ? theme.dim : theme.fg
        hint: mixer.strings.t(item.control?.muted ? "unmute" : "mute")+" "+item.title
        pad: Style.space(3)
        property var captured
        onPressed: captured=item.modelData
        onClicked: mixer.audio.change(captured,0,true)
      }
      Item {
        Layout.preferredWidth: Style.space(mixer.theme.fusion ? 104 : 88)
        Layout.fillHeight: true
        Label {
          anchors.left: parent.left
          anchors.right: ordinal.left
          anchors.rightMargin: ordinal.visible ? Style.space(2) : 0
          anchors.verticalCenter: parent.verticalCenter
          font.family: mixer.theme.family
          color: mixer.theme.fg
          text: item.modelData.label
        }
        Label {
          id: ordinal
          font.family: mixer.theme.family
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          visible: !!item.suffix
          color: mixer.theme.fg
          text: item.suffix
        }
      }
      Rail {
        theme: mixer.theme
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Accessible.name: item.title
        value: item.control?.volume ?? 0
        // Muted streams keep their level, but should not look audible.
        opacity: item.control?.muted ? 0.4 : 1
        continuous: true
        property var captured
        onStarted: captured = item.modelData
        onMoved: next => mixer.audio.change(captured,next,false)
        onCommitted: next => mixer.audio.change(captured,next,false)
      }
      Label {
        Layout.preferredWidth: Style.space(36)
        horizontalAlignment: Text.AlignRight
        color: item.control?.muted ? mixer.theme.dim : mixer.theme.fg
        font.family: mixer.theme.family
        text: Math.round((item.control?.volume ?? 0)*100)+"%"
      }
    }
  }
}
