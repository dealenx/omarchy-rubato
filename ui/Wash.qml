pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// Render the static, sanitized thumbnail at quarter resolution before blur.
// The gradient and the blur share a rounded mask independent of the controls.
Item {
  id: wash
  required property Tokens theme
  property string image
  property real shift: 0
  readonly property bool gpu: GraphicsInfo.api !== GraphicsInfo.Software
  Rectangle {
    id: mask
    anchors.fill: parent
    radius: wash.theme.radius
    visible: false
    layer.enabled: wash.gpu
    gradient: Gradient {
      GradientStop { position: 0; color: "white" }
      GradientStop { position: wash.theme.minimal ? 0.77 : 0.82; color: "transparent" }
    }
  }
  Item {
    anchors.fill: parent
    layer.enabled: wash.gpu
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: mask
      maskSpreadAtMin: 1
      maskThresholdMin: 0.5
    }
    Shape {
      anchors.fill: parent
      visible: wash.gpu
      ShapePath {
        strokeWidth: -1
        fillGradient: RadialGradient {
          centerX: wash.width*(wash.theme.minimal ? 0.5 : 0.09)
          centerY: 0
          centerRadius: wash.width * (wash.theme.minimal ? 0.68 : 0.92)
          focalX: centerX
          focalY: 0
          GradientStop { position: 0; color: Qt.alpha(wash.theme.accent,wash.theme.light ? 0.18 : 0.23) }
          GradientStop { position: 1; color: "transparent" }
        }
        PathLine { x: wash.width }
        PathLine { x: wash.width; y: wash.height }
        PathLine { x: 0; y: wash.height }
        PathLine { x: 0; y: 0 }
      }
    }
    Image {
      id: thumb
      visible: false
      source: wash.gpu ? wash.image : ""
      asynchronous: true
      sourceSize: Qt.size(100,100)
      width: 100
      height: 100
      fillMode: Image.PreserveAspectCrop
    }
    MultiEffect {
      visible: wash.gpu
      source: thumb
      width: 100
      height: 100
      transformOrigin: Item.TopLeft
      scale: 4
      x: -wash.width*0.1 - (wash.theme.minimal ? 8 : 60)
      y: wash.shift-wash.height*0.1 - (wash.theme.minimal ? 64 : 72)
      blurEnabled: true
      blur: 0.92
      blurMax: 48
      saturation: 0.55
      opacity: wash.theme.light ? 0.12 : wash.theme.minimal ? 0.19 : 0.24
    }
    Rectangle {
      visible: !wash.gpu
      anchors.fill: parent
      radius: wash.theme.radius
      gradient: Gradient {
        GradientStop { position: 0; color: Qt.alpha(wash.theme.accent,0.19) }
        GradientStop { position: 0.75; color: "transparent" }
      }
    }
  }
}
