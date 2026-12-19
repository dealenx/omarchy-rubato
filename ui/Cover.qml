pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons as Commons
import qs.Ui as Ui

// An original equalizer tile. Never pass player-provided artwork URLs to Qt.
Rectangle {
  id: tile
  property string source: ""
  property color accent: Commons.Color.accent
  Ui.SizedImage {
    id: coverImage
    anchors.fill: parent
    url: tile.source
    cache: false
    visible: status === Image.Ready
  }
  radius: width * 0.12
  color: Qt.alpha(tile.accent, 0.15)

  Row {
    visible: !coverImage.visible
    anchors.centerIn: parent
    height: tile.height
    spacing: Math.max(1, Math.round(tile.width * 0.055))
    Repeater {
      model: [0.24, 0.53, 0.36, 0.64, 0.28]
      Rectangle {
        required property real modelData
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(1, Math.round(tile.width * 0.065))
        height: Math.round(tile.height * modelData)
        radius: width / 2
        color: tile.accent
      }
    }
  }
}
