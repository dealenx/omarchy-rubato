pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons

Rectangle {
  id: header
  required property Tokens tokens
  required property var row
  required property var artwork
  required property string unknown
  property bool preview: false
  readonly property alias coverItem: cover
  readonly property bool landscape: !preview && cover.aspect >= 1.45
  signal coverClicked()
  readonly property bool stacked: tokens.minimal
  readonly property bool fusion: !stacked && !tokens.nativeStyle
  readonly property int inset: fusion ? Style.space(14) : 0
  readonly property int alignment: stacked ? Text.AlignHCenter : Text.AlignLeft
  readonly property string family: tokens.nativeStyle ? Style.font.family : "sans-serif"
  implicitHeight: layout.implicitHeight + 2 * inset
  radius: tokens.radius
  color: "transparent"
  gradient: Gradient {
    orientation: Gradient.Horizontal
    GradientStop { position: 0; color: Qt.alpha(header.tokens.accent, header.fusion ? 0.18 : 0) }
    GradientStop { position: 1; color: Qt.alpha(header.tokens.accent, header.fusion ? 0.04 : 0) }
  }

  GridLayout {
    id: layout
    x: header.inset
    y: header.inset
    width: parent.width - 2 * header.inset
    columns: header.stacked ? 1 : 2
    columnSpacing: Style.space(14)
    rowSpacing: Style.space(14)
    Cover {
      id: cover
      readonly property real size: header.preview ? Style.space(header.stacked ? 58 : 44) : header.tokens.cover
      Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
      Layout.preferredWidth: Math.min(layout.width, header.landscape
        ? (header.stacked ? layout.width : Math.min(layout.width * 0.44, size * aspect)) : size)
      Layout.preferredHeight: header.landscape ? Layout.preferredWidth / Math.min(aspect, 2.4) : size
      radius: header.tokens.radius
      artwork: header.artwork
      accent: header.tokens.accent
      MouseArea {
        anchors.fill: parent
        enabled: !header.preview
        cursorShape: Qt.PointingHandCursor
        onClicked: header.coverClicked()
      }
    }
    ColumnLayout {
      Layout.fillWidth: true
      Layout.minimumWidth: 0
      spacing: Style.space(header.tokens.nativeStyle ? 3 : 5)
      Label {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        horizontalAlignment: header.alignment
        color: header.tokens.accent
        font.pixelSize: Style.font.bodySmall
        font.family: header.family
        font.weight: Font.DemiBold
        font.letterSpacing: header.fusion ? Style.space(1) : 0
        font.capitalization: header.fusion ? Font.AllUppercase : Font.MixedCase
        text: header.row?.source || header.unknown
      }
      Label {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        horizontalAlignment: header.alignment
        font.family: header.family
        font.bold: true
        font.pixelSize: header.tokens.nativeStyle || header.preview ? Style.font.subtitle : header.stacked ? Style.space(21) : Style.space(18)
        maximumLineCount: header.tokens.nativeStyle || header.preview ? 1 : 2
        wrapMode: Text.Wrap
        text: header.row?.title || header.row?.artist || header.row?.source || ""
      }
      Label {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        horizontalAlignment: header.alignment
        font.family: header.family
        font.pixelSize: header.tokens.nativeStyle ? Style.font.body : Style.font.subtitle
        opacity: 0.85
        text: [header.row?.title && header.row?.artist, header.row?.album].filter(Boolean).join(" · ")
        visible: !!text
      }
    }
  }
}
