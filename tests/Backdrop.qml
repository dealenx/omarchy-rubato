import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons as Commons

// A plain wallpaper for documentation screenshots, in the theme's colors.
PanelWindow {
  anchors { top: true; right: true; bottom: true; left: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Background
  id: backdrop
  function mix(amount) { return Qt.tint(Commons.Color.background, Qt.alpha(Commons.Color.accent, amount)) }
  color: Commons.Color.background
  Rectangle {
    anchors.fill: parent
    gradient: Gradient {
      GradientStop { position: 0; color: backdrop.mix(0.2) }
      GradientStop { position: 0.6; color: backdrop.mix(0.08) }
      GradientStop { position: 1; color: backdrop.mix(0.02) }
    }
  }
}
