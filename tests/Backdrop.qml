import QtQuick
import Quickshell
import Quickshell.Wayland

// A plain wallpaper for documentation screenshots.
PanelWindow {
  anchors { top: true; right: true; bottom: true; left: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Background
  color: "#0d1719"
  Rectangle {
    anchors.fill: parent
    gradient: Gradient {
      GradientStop { position: 0; color: "#1d3b40" }
      GradientStop { position: 0.6; color: "#122427" }
      GradientStop { position: 1; color: "#0d1719" }
    }
  }
}
