pragma ComponentBehavior: Bound
import QtQuick
import qs.Ui as Ui
import qs.Commons

Ui.KeyboardPanel {
  id: popup
  property var widget: null
  anchorItem: widget
  bar: widget?.bar ?? null
  owner: widget
  open: !!widget?.opened
  property Tokens tokens: Tokens { preset: popup.widget?.mediaService?.prefs.appearance.preset ?? "fusion" }
  contentWidth: fittedContentWidth(tokens.width)
  contentHeight: fittedContentHeight(loadedContentHeight)
  focusTarget: loadedContent
  property Translations catalog: Translations { directory: Qt.resolvedUrl("../i18n") }
  content: Component {
    MediaPanel {
      service: popup.widget?.mediaService ?? null
      strings: popup.catalog
      showing: popup.open
      onDismiss: popup.widget?.close()
    }
  }
}
