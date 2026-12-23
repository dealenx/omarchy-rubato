pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.Commons

// Own the transparent layer so the reveal, corner mask and border belong to
// one surface. The bar still coordinates ownership and outside dismissal.
PanelWindow { // qmllint disable uncreatable-type
  id: popup
  property var widget: null
  readonly property var bar: widget?.bar
  readonly property var host: widget?.window
  readonly property string edge: bar?.position || "top"
  readonly property bool vertical: edge === "left" || edge === "right"
  readonly property int strip: bar?.barSize || 0
  readonly property bool open: !!widget?.opened
  readonly property alias loadedContent: panel
  readonly property int gutter: panel.visuals.gutter
  readonly property int offset: strip + gutter
  readonly property bool fromEnd: edge === "bottom" || edge === "right"
  readonly property point origin: {
    const transform = tracker.transform
    return widget && host ? widget.mapToItem(host.contentItem,widget.width/2,widget.height/2) : Qt.point(0,0)
  }
  screen: host?.screen ?? null
  color: "transparent"
  visible: !!widget && !widget.mediaService?.locked && (open || reveal > 0)
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "rubato-panel"
  WlrLayershell.keyboardFocus: !open ? WlrKeyboardFocus.None :
    prime.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
  anchors { top: true; bottom: true; left: true; right: true }
  TransformWatcher { id: tracker; a: popup.host?.contentItem ?? null; b: popup.widget }
  Translations { id: catalog; directory: Qt.resolvedUrl("../i18n") }
  property string openingScreen: ""
  onBackingWindowVisibleChanged: if (open && backingWindowVisible) prime.restart()
  Connections {
    target: Quickshell
    function onScreensChanged() {
      if (popup.open && !Quickshell.screens.some(s=>s.name===popup.openingScreen)) popup.widget?.close()
    }
  }
  Timer { id: prime; interval: 75 }
  onOpenChanged: {
    if (open) {
      openingScreen = host?.screen?.name ?? ""
      bar?.requestPopout(widget)
      prime.restart()
      Qt.callLater(function() { if (popup.open) panel.forceActiveFocus() })
    } else {
      prime.stop()
      bar?.releasePopout(widget)
    }
  }
  property real reveal: 0
  Component.onCompleted: reveal = Qt.binding(function(){ return popup.open ? 1 : 0 })
  Behavior on reveal {
    enabled: !popup.widget?.mediaService?.locked
    NumberAnimation { duration: popup.open ? panel.visuals.duration : panel.visuals.exit; easing.type: Easing.Bezier; easing.bezierCurve: [0.2,0.75,0.25,1,1,1] }
  }
  // Leave the real bar interactive, even during a press on a transport.
  mask: Region {
    x: popup.edge === "left" ? popup.strip : 0
    y: popup.edge === "top" ? popup.strip : 0
    width: popup.open ? popup.width - (popup.vertical ? popup.strip : 0) : 0
    height: popup.open ? popup.height - (popup.vertical ? 0 : popup.strip) : 0
  }
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    onClicked: popup.widget?.close()
  }
  Variants {
    model: popup.open ? Quickshell.screens : []
    delegate: Component {
      PanelWindow { // qmllint disable uncreatable-type
        required property var modelData
        screen: modelData
        visible: popup.open && !!popup.screen && modelData.name !== popup.screen.name
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.layer: WlrLayer.Overlay
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: popup.widget?.close() }
      }
    }
  }
  Item {
    id: card
    width: Math.max(1, Math.min(panel.visuals.width, popup.width-2*popup.gutter-(popup.vertical?popup.strip:0)))
    height: Math.max(1,Math.min(panel.implicitHeight,popup.height-2*popup.gutter-(popup.vertical?0:popup.strip)))
    function clamp(center, size, max) { return Math.round(Math.max(popup.gutter,Math.min(center-size/2,max-size-popup.gutter))) }
    readonly property real shift: (1-popup.reveal)*Style.space(8)*(popup.fromEnd ? 1 : -1)
    x: popup.vertical ? (popup.fromEnd ? popup.width-width-popup.offset : popup.offset)+shift : clamp(popup.origin.x,width,popup.width)
    y: !popup.vertical ? (popup.fromEnd ? popup.height-height-popup.offset : popup.offset)+shift : clamp(popup.origin.y,height,popup.height)
    transformOrigin: popup.vertical ? (popup.fromEnd ? Item.Right : Item.Left) : popup.fromEnd ? Item.Bottom : Item.Top
    opacity: popup.reveal
    scale: 0.97+0.03*popup.reveal
    RectangularShadow {
      anchors.fill: parent
      visible: panel.visuals.fusion && GraphicsInfo.api !== GraphicsInfo.Software
      radius: panel.visuals.radius
      blur: Style.space(24)
      offset: Qt.vector2d(0,Style.space(8))
      cached: true
      color: "#22000000"
    }
    Item {
      id: revealClip
      readonly property real fraction: 0.1+0.9*popup.reveal
      width: card.width*(popup.vertical?fraction:1)
      height: card.height*(popup.vertical?1:fraction)
      x: popup.fromEnd ? card.width-width : 0
      y: popup.fromEnd ? card.height-height : 0
      clip: popup.reveal < 1
      MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
      MediaPanel {
        id: panel
        width: card.width
        height: card.height
        x: -revealClip.x
        y: -revealClip.y
        service: popup.widget?.mediaService ?? null
        strings: catalog
        closing: popup.reveal > 0
        showing: popup.open
        LayoutMirroring.enabled: I18n.rightToLeft
        LayoutMirroring.childrenInherit: true
        onDismiss: popup.widget?.close()
      }
    }
  }
}
