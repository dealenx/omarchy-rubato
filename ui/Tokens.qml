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
  readonly property int duration: motion ? Style.duration(180) : 0
  readonly property int exit: motion ? Style.duration(120) : 0
  readonly property int feedback: motion ? Style.duration(120) : 0
  // Every style uses the theme font and Omarchy's gaps. Native keeps the
  // host's own corners, square by default. Fusion runs video thumbnails across
  // the top of the panel, sets album covers beside the title and draws levels as a segmented meter. Minimal centers
  // the cover and removes card fills.
  readonly property bool round: !nativeStyle || Style.cornerRadius > 0
  function corner(px) {
    return nativeStyle ? Math.min(Style.space(px), Style.cornerRadius) : Math.round(Style.space(px) * 0.75)
  }
  readonly property string family: Style.font.family
  readonly property bool wash: dynamic
  readonly property int cover: Style.space(nativeStyle ? 64 : minimal ? 148 : 92)
  readonly property int radius: nativeStyle ? Style.cornerRadius : corner(18)
  readonly property int frame: minimal ? 1 : Math.max(1, Style.space(2))
  readonly property color frameColor: !nativeStyle ? Qt.tint(bg, Qt.alpha(accent, minimal ? 0.35 : 0.7))
    : custom || dynamic ? accent : Commons.Color.popups.border
  readonly property int gutter: Style.gapsOut
  readonly property int button: Style.space(nativeStyle ? 36 : minimal ? 42 : 46)
  readonly property int width: Style.space(nativeStyle ? 340 : minimal ? 330 : 386)
  readonly property int inset: Style.space(nativeStyle ? 14 : minimal ? 18 : 20)
  readonly property int vertical: Style.space(nativeStyle ? 14 : minimal ? 18 : 20)
  readonly property bool systemLight: Palette.luminance(Commons.Color.popups.background) > 0.45
  // The bar always matches Omarchy, even when the panel theme does not.
  property bool followSystem: false
  readonly property bool light: followSystem ? systemLight : appearance?.themeMode === "light" || (appearance?.themeMode !== "dark" && systemLight)
  readonly property bool custom: light !== systemLight
  readonly property color bg: !custom ? Commons.Color.popups.background : light ? "#f7f8fc" : "#14251f"
  // The bar can sit on the wallpaper, where Omarchy picks its own text color.
  property color barInk: "transparent"
  readonly property color fg: barInk.a > 0 ? barInk : !custom ? Commons.Color.popups.text : light ? "#292f49" : "#e5f4ee"
  readonly property color dim: Qt.tint(bg, Qt.alpha(fg, light ? 0.78 : 0.72))
  readonly property color line: light ? "#22112244" : "#22ffffff"
  readonly property color soft: light ? "#0c122244" : "#0effffff"
  // Drawn over transparent controls. Tinting a transparent color darkens it.
  readonly property color hover: light ? "#14122244" : "#1cffffff"
  readonly property color raised: Qt.alpha(accent, light ? 0.14 : 0.18)
  readonly property int cardRadius: corner(12)
  readonly property color cardFill: fusion ? soft : "transparent"
  readonly property color theme: !custom ? Commons.Color.accent : light ? "#2459bc" : "#94d7bc"
  readonly property bool dynamic: appearance?.colorMode === "dynamic" && !!service?.artwork.decoded
  property color accent: service?.artwork.decoded && (dynamic || appearance?.artworkAccent)
    ? service.artwork.accentFor(bg, theme) : theme
  Behavior on accent { ColorAnimation { duration: t.duration } }
}
