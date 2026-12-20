pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons as Commons
import QtQuick.Effects
import qs.Commons

// An original equalizer tile. Never pass player-provided artwork URLs to Qt.
Rectangle {
  id: tile
  required property var artwork
  readonly property string source: artwork?.image ?? ""
  property color accent: Commons.Color.accent
  readonly property bool ready: coverImage.status === Image.Ready
  readonly property real aspect: ready && coverImage.sourceSize.height > 0
    ? coverImage.sourceSize.width / coverImage.sourceSize.height : 1
  readonly property bool rounded: ready && radius > 0 && visible && GraphicsInfo.api !== GraphicsInfo.Software
  Rectangle {
    id: mask
    anchors.fill: parent
    visible: false
    layer.enabled: tile.rounded
    radius: tile.radius
    color: "white"
  }
  Image {
    id: coverImage
    // The helper limits both dimensions to 512px. Use the actual ratio so
    // landscape covers need neither a stretched decode nor a square crop.
    anchors.fill: parent
    source: tile.source
    asynchronous: true
    onStatusChanged: {
      if (status !== Image.Ready && status !== Image.Error) return
      const owner = tile.artwork
      if (!owner || !tile.source) return
      const ticket = owner.generation
      const path = tile.source
      const ok = status === Image.Ready
      Qt.callLater(function() { owner?.reportDecode(ticket, path, ok) })
    }
    cache: false
    fillMode: Image.PreserveAspectFit
    opacity: tile.ready ? 1 : 0
    Behavior on opacity {
      enabled: tile.ready && tile.visible
      NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
    }
    layer.enabled: tile.rounded
    layer.effect: MultiEffect {
      maskEnabled: true
      maskThresholdMin: 0.3
      maskSpreadAtMin: 0.3
      maskSource: mask
    }
  }
  radius: width * 0.12
  color: Qt.alpha(tile.accent, 0.15)

  Row {
    visible: !tile.ready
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
