import QtQuick
import qs.Commons
import qs.Commons as Commons

QtObject {
  property string preset: "fusion"
  property color accent: Commons.Color.accent
  readonly property bool nativeStyle: preset === "native"
  readonly property bool minimal: preset === "minimal"
  readonly property int gap: Style.space(nativeStyle ? 8 : minimal ? 14 : 12)
  readonly property int cover: Style.space(nativeStyle ? 64 : minimal ? 156 : 96)
  readonly property int radius: nativeStyle ? Style.cornerRadius : Style.space(minimal ? 14 : 10)
  readonly property int button: Style.space(nativeStyle ? 32 : minimal ? 46 : 42)
  readonly property int width: Style.space(nativeStyle ? 312 : minimal ? 332 : 386)
}
