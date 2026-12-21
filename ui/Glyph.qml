import QtQuick
import QtQuick.Shapes
import "Icons.js" as Icons

Item {
  id: root
  property string name
  property color ink
  Shape {
    width: 24
    height: 24
    transformOrigin: Item.TopLeft
    scale: root.width / 24
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: root.ink
      fillColor: ["previous","next","play","pause"].includes(root.name) ? root.ink : "transparent"
      strokeWidth: root.name === "settings" ? 4 : 1.6
      capStyle: ShapePath.RoundCap
      joinStyle: ShapePath.RoundJoin
      PathSvg { path: Icons.path(root.name) }
    }
  }
}
