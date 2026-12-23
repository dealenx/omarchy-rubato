pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.Commons

Item {
  id: row
  required property Tokens theme
  required property string title
  required property var value
  property var choices: []
  property var format: v => String(v)
  signal edited(var next)
  readonly property bool toggle: typeof value === "boolean"
  implicitHeight: Style.space(38)
  opacity: enabled ? 1 : 0.4
  width: parent?.width ?? 0
  // Fit the widest choice so neither the control nor its menu is cut short.
  readonly property real widest: Math.ceil(Math.max(0, ...choices.map(v => metrics.advanceWidth(format(v)))))
  FontMetrics { id: metrics; font: display.font }
  Label {
    anchors.left: parent.left
    anchors.right: row.toggle ? pill.left : selector.left
    anchors.rightMargin: Style.space(6)
    height: parent.height
    text: row.title
    color: row.theme.fg
    font.family: row.theme.family
    font.pixelSize: Style.space(13)
  }
  Rectangle {
    id: pill
    visible: row.toggle
    anchors.right: parent.right
    anchors.rightMargin: Style.space(3)
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(32)
    height: Style.space(18)
    radius: height/2
    color: row.value ? row.theme.accent : row.theme.line
    border.width: click.activeFocus || hit.containsMouse ? 1 : 0
    border.color: row.theme.fg
    Behavior on color { ColorAnimation { duration: row.theme.feedback } }
    Rectangle {
      width: Style.space(12)
      height: width
      radius: width/2
      x: Style.space(row.value ? 17 : 3)
      anchors.verticalCenter: parent.verticalCenter
      color: row.value ? row.theme.bg : row.theme.fg
      Behavior on x { NumberAnimation { duration: row.theme.feedback } }
    }
  }
  Item {
    id: click
    visible: row.toggle
    anchors.fill: parent
    activeFocusOnTab: visible
    Accessible.role: Accessible.CheckBox
    Accessible.name: row.title
    Accessible.checked: !!row.value
    Accessible.onPressAction: row.edited(!row.value)
    Keys.onSpacePressed: row.edited(!row.value)
    Keys.onReturnPressed: row.edited(!row.value)
    MouseArea {
      id: hit
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: row.edited(!row.value)
    }
  }
  Controls.ComboBox {
    id: selector
    visible: !row.toggle
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: Math.min(row.width*0.6,Math.max(Style.space(55),row.widest+Style.space(33)))
    height: Style.space(28)
    Accessible.name: row.title
    model: row.choices
    leftPadding: Style.space(mirrored ? 21 : 9)
    rightPadding: Style.space(mirrored ? 9 : 21)
    currentIndex: row.choices.indexOf(row.value)
    onActivated: index => row.edited(row.choices[index])
    contentItem: Label {
      id: display
      color: row.theme.fg
      font.family: row.theme.family
      text: row.toggle ? "" : row.format(row.value)
    }
    indicator: Glyph {
      name: "down"
      width: Style.space(10)
      height: width
      x: selector.mirrored ? Style.space(7) : selector.width-width-Style.space(7)
      anchors.verticalCenter: parent.verticalCenter
      ink: row.theme.dim
    }
    background: Rectangle {
      radius: Style.space(row.theme.nativeStyle ? 2 : 7)
      color: selector.hovered ? row.theme.hover : row.theme.soft
      border.color: selector.activeFocus ? row.theme.accent : row.theme.line
    }
    popup: Controls.Popup {
      width: selector.width
      implicitHeight: Math.min(Style.space(200),list.contentHeight+4)
      padding: 2
      margins: 6
      y: selector.height
      background: Rectangle { color: row.theme.bg; radius: Style.space(row.theme.nativeStyle ? 2 : 7); border.color: row.theme.line }
      contentItem: ListView {
        id: list
        clip: true
        implicitHeight: contentHeight
        model: selector.delegateModel
        currentIndex: selector.highlightedIndex
      }
    }
    delegate: Controls.ItemDelegate {
      id: option
      required property int index
      required property var modelData
      width: selector.width-4
      height: Style.space(28)
      leftPadding: Style.space(7)
      rightPadding: Style.space(7)
      contentItem: Label {
        font.family: row.theme.family
        color: selector.currentIndex === option.index ? row.theme.accent : row.theme.fg
        text: row.format(option.modelData)
      }
      background: Rectangle { radius: Style.space(row.theme.nativeStyle ? 0 : 5); color: selector.highlightedIndex === option.index ? row.theme.hover : "transparent" }
    }
  }
}
