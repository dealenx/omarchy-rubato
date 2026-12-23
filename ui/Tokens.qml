import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Palette.js" as Palette

QtObject {
  id: t
  property var service: null
  readonly property var appearance: service?.prefs.appearance
  property string preset: appearance?.preset ?? "fusion"
  readonly property bool nativeStyle: preset === "native"
  readonly property bool minimal: preset === "minimal"
  readonly property bool fusion: preset === "fusion"
  readonly property bool motion: appearance?.motion !== false && !Style.reduceMotion
  readonly property int duration: motion ? Style.duration(260) : 0
  readonly property int feedback: motion ? Style.duration(140) : 0
  readonly property string family: nativeStyle ? Style.font.family : "sans-serif"
  readonly property int cover: Style.space(nativeStyle ? 54 : minimal ? 154 : 92)
  readonly property int radius: Style.space(nativeStyle ? 0 : minimal ? 22 : 18)
  readonly property int button: Style.space(nativeStyle ? 34 : 44)
  readonly property int width: Style.space(nativeStyle ? 318 : minimal ? 326 : 386)
  readonly property int inset: Style.space(nativeStyle ? 13 : minimal ? 23 : 20)
  readonly property int vertical: Style.space(nativeStyle ? 13 : minimal ? 19 : 20)
  readonly property bool systemLight: Palette.luminance(Commons.Color.popups.background) > 0.45
  // The bar always matches Omarchy, even when the panel theme does not.
  property bool followSystem: false
  readonly property bool light: followSystem ? systemLight : appearance?.themeMode === "light" || (appearance?.themeMode !== "dark" && systemLight)
  readonly property bool custom: light !== systemLight
  readonly property color bg: !custom ? Commons.Color.popups.background : light ? "#f7f8fc" : "#14251f"
  readonly property color fg: !custom ? Commons.Color.popups.text : light ? "#292f49" : "#e5f4ee"
  readonly property color dim: Qt.tint(bg, Qt.alpha(fg, light ? 0.78 : 0.72))
  readonly property color line: light ? "#22112244" : "#22ffffff"
  readonly property color soft: light ? "#0c122244" : "#0effffff"
  // Drawn over transparent controls. Tinting a transparent color darkens it.
  readonly property color hover: light ? "#14122244" : "#1cffffff"
  readonly property color raised: Qt.alpha(accent, light ? 0.14 : 0.18)
  readonly property int cardRadius: Style.space(nativeStyle ? 0 : 12)
  readonly property color theme: !custom ? Commons.Color.accent : light ? "#2459bc" : "#94d7bc"
  readonly property bool dynamic: appearance?.colorMode === "dynamic" && !!service?.artwork.decoded
  property color accent: service?.artwork.decoded && (dynamic || appearance?.artworkAccent)
    ? service.artwork.accentFor(bg, theme) : theme
  Behavior on accent { ColorAnimation { duration: t.duration } }
}
