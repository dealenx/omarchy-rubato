pragma ComponentBehavior: Bound
import QtQuick
import "Palette.js" as Palette
import "../media/SessionModel.js" as Model
import QtQuick.Controls as Controls
import QtQuick.Effects
import qs.Commons

Item {
  id: header
  required property Tokens tokens
  required property var row
  required property var artwork
  required property string unknown
  property var strings
  property bool preview: false
  property bool pinned: false
  readonly property alias coverItem: cover
  readonly property bool metadataFocused: info.activeFocus
  // Fusion can spread the cover across the panel, behind the title.
  readonly property bool hero: tokens.fusion && !preview
    && Model.banner(tokens.appearance?.coverLayout ?? "auto", cover.ready, cover.aspect, row?.album)
  readonly property bool stacked: tokens.minimal && !preview
  // Hold the cover height between tracks, while the next cover loads.
  property bool art: cover.ready
  Connections {
    target: cover
    function onReadyChanged() { if (cover.ready) header.art = true }
  }
  Timer { interval: 700; running: header.art && !cover.ready; onTriggered: header.art = false }
  readonly property int heroHeight: Style.space(art ? 204 : 132)
  readonly property bool landscape: !preview && !hero && cover.aspect >= 1.45
  readonly property int gap: Style.space(tokens.nativeStyle ? 10 : 15)
  readonly property int size: preview ? Style.space(44) : tokens.cover
  readonly property string family: tokens.family
  readonly property string details: [row?.title,row?.artist,row?.album].filter(Boolean).join(" · ")
  // Estimated combined gradient and image contribution at each text row.
  // Keep the static theme and the flat preview untouched.
  function readable(ink, amount, alpha=1) {
    if (preview || !tokens.dynamic) return ink
    const surface = Palette.blend(tokens.bg,tokens.accent,hero || !tokens.wash ? 0 : amount*0.6)
    const c = Palette.headerInk(ink,surface,alpha)
    return Qt.rgba(c.r,c.g,c.b,1)
  }
  signal coverClicked()
  signal swipe(var captured, string action)
  implicitHeight: hero ? heroHeight-tokens.vertical : stacked ? cover.height+gap+info.height : Math.max(cover.height, info.height)

  RectangularShadow {
    anchors.fill: cover
    radius: cover.radius
    blur: Style.space(16)
    offset: Qt.vector2d(0,Style.space(5))
    color: "#33000000"
    visible: !header.preview && !header.hero && !header.tokens.nativeStyle && GraphicsInfo.api !== GraphicsInfo.Software
    cached: true
  }
  Cover {
    id: cover
    width: header.hero ? header.width+2*(header.tokens.inset-header.tokens.frame) : Math.min(header.width, header.landscape ?
      (header.stacked ? header.width : Math.min(header.width*0.44,header.size*aspect)) : header.size)
    height: header.hero ? header.heroHeight-header.tokens.frame : header.landscape ? width/Math.min(aspect,2.4) : width
    x: header.hero ? header.tokens.frame-header.tokens.inset : header.stacked ? (header.width-width)/2 : 0
    y: header.hero ? header.tokens.frame-header.tokens.vertical : header.stacked ? 0 : Math.round((header.height-height)/2)
    radius: header.hero ? Math.max(0,header.tokens.radius-header.tokens.frame) : header.tokens.corner(12)
    artwork: header.artwork
    motion: header.tokens.motion
    accent: header.tokens.accent
    MouseArea {
      anchors.fill: parent
      enabled: !header.preview
      cursorShape: header.tokens.service?.prefs.playback.swipe ? Qt.SizeHorCursor : Qt.PointingHandCursor
      property point start
      property var captured
      onPressed: e => { start = Qt.point(e.x,e.y); captured = header.row }
      onReleased: e => {
        const dx = e.x-start.x, dy = e.y-start.y
        if (header.tokens.service?.prefs.playback.swipe && Math.abs(dx)>32 && Math.abs(dx)>Math.abs(dy))
          header.swipe(captured, dx<0 ? "next" : "previous")
        else if (Math.hypot(dx,dy)<8) header.coverClicked()
      }
    }
  }
  Rectangle {
    // Fade into the panel. The text always sits on at least 80% background.
    visible: header.hero
    x: cover.x
    y: cover.y
    width: cover.width
    height: cover.height+1
    readonly property color base: header.tokens.bg
    readonly property real textStart: Math.max(0.05,(info.y-cover.y)/Math.max(1,height))
    gradient: Gradient {
      GradientStop { position: 0; color: Qt.alpha(fade.base,0) }
      GradientStop { position: fade.textStart*0.45; color: Qt.alpha(fade.base,0.08) }
      GradientStop { position: fade.textStart; color: Qt.alpha(fade.base,0.82) }
      GradientStop { position: Math.min(0.98,fade.textStart+0.25); color: Qt.alpha(fade.base,0.95) }
      GradientStop { position: 1; color: fade.base }
    }
    id: fade
  }
  Rectangle {
    // The status tag stays legible on any cover.
    visible: header.hero
    x: source.x+info.x-Style.space(8)
    y: source.y+info.y-Style.space(5)
    width: source.width+Style.space(16)
    height: source.height+Style.space(10)
    radius: header.tokens.corner(8)
    color: Qt.alpha(header.tokens.bg,0.88)
    border.width: 1
    border.color: header.tokens.frameColor
  }
  Item {
    id: info
    x: header.hero || header.stacked ? 0 : cover.width+header.gap
    width: Math.max(0,header.width-x)
    height: (header.hero ? 0 : source.height + Style.space(5)) + Style.space(5) + title.height + artist.height + album.height
    y: header.hero ? header.height-height : header.stacked ? cover.height+header.gap : Math.round((header.height-height)/2)
    activeFocusOnTab: !header.preview
    Accessible.name: header.details
    Accessible.role: Accessible.StaticText
    HoverHandler { id: hover }
    Controls.ToolTip.visible: (hover.hovered || activeFocus) && !!header.details
    Controls.ToolTip.text: header.details.replace(/&/g,"&amp;").replace(/</g,"&lt;")
    Controls.ToolTip.delay: 350
    Row {
      id: source
      x: header.hero ? Style.space(2) : header.stacked ? (info.width-width)/2 : 0
      // In the hero the tag sits in the panel's top corner.
      y: header.hero ? -info.y : 0
      spacing: Style.space(6)
      height: Style.space(header.tokens.nativeStyle ? 13 : 12)
      Rectangle {
        width: Style.space(6)
        height: width
        radius: header.tokens.round ? width/2 : 0
        anchors.verticalCenter: parent.verticalCenter
        color: header.row?.playing ? status.color : "transparent"
        border.color: status.color
        border.width: 1
      }
      Label {
        id: status
        width: Math.max(0,Math.min(implicitWidth,info.width-Style.space(12)))
        height: parent.height
        font.family: header.family
        font.weight: Font.DemiBold
        font.pixelSize: Style.space(header.tokens.nativeStyle ? 10 : 11)
        font.letterSpacing: 0.25
        color: header.readable(header.row?.playing ? header.tokens.accent : header.tokens.dim, header.tokens.light ? 0.24 : 0.36)
        text: [header.strings?.t(header.row?.playing ? "playing" : "paused"), header.row?.source || header.unknown,
          header.pinned && header.strings?.t("pinState")].filter(Boolean).join(" · ")
      }
    }
    Label {
      id: title
      y: header.hero ? 0 : source.height+Style.space(5)
      width: parent.width
      horizontalAlignment: header.stacked ? Text.AlignHCenter : Text.AlignLeft
      font.family: header.family
      readonly property int titleSize: Style.space(header.hero ? 19 : header.stacked ? 16 : header.tokens.fusion && !header.preview ? 17 : 14)
      font.bold: true
      font.pixelSize: titleSize
      height: Math.max(1,Math.round(implicitHeight/lineHeight))*lineHeight
      lineHeightMode: Text.FixedHeight
      lineHeight: Math.round(font.pixelSize*1.2)
      maximumLineCount: header.preview ? 1 : 2
      wrapMode: Text.Wrap
      color: header.tokens.fg
      text: header.row?.title || header.row?.artist || header.row?.source || ""
    }
    Label {
      id: artist
      y: title.y+title.height+Style.space(header.hero ? 2 : 5)
      width: parent.width
      horizontalAlignment: title.horizontalAlignment
      height: text ? Style.space(header.tokens.nativeStyle ? 18 : 20) : 0
      font.family: header.family
      font.pixelSize: Style.space(header.tokens.nativeStyle ? 12 : 13)
      color: header.readable(header.tokens.dim,0.26)
      text: header.row?.title ? header.row.artist || "" : ""
    }
    Label {
      id: album
      y: artist.y+artist.height
      width: parent.width
      height: text ? Style.space(18) : 0
      font.family: header.family
      font.pixelSize: Style.space(12)
      color: header.readable(header.tokens.dim,0.23,0.83)
      opacity: 0.83
      text: header.tokens.fusion && !header.preview ? header.row?.album ?? "" : ""
    }
  }
}
