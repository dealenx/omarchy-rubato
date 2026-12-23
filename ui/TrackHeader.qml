pragma ComponentBehavior: Bound
import QtQuick
import "Palette.js" as Palette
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
  readonly property bool landscape: !preview && cover.aspect >= 1.45
  readonly property bool stacked: tokens.minimal && !preview
  readonly property int gap: Style.space(tokens.nativeStyle ? 10 : 15)
  readonly property int size: preview ? Style.space(44) : tokens.cover
  readonly property string family: tokens.family
  readonly property string details: [row?.title,row?.artist,row?.album].filter(Boolean).join(" · ")
  // Estimated combined gradient and image contribution at each text row.
  // Keep the static theme and the flat preview untouched.
  function readable(ink, amount, alpha=1) {
    if (preview || !tokens.dynamic) return ink
    const surface = Palette.blend(tokens.bg,tokens.accent,tokens.nativeStyle ? 0 : amount)
    const c = Palette.headerInk(ink,surface,alpha)
    return Qt.rgba(c.r,c.g,c.b,1)
  }
  signal coverClicked()
  signal swipe(var captured, string action)
  implicitHeight: stacked ? cover.height + gap + info.height : Math.max(cover.height, info.height)

  RectangularShadow {
    anchors.fill: cover
    radius: cover.radius
    blur: Style.space(16)
    offset: Qt.vector2d(0,Style.space(5))
    color: "#33000000"
    visible: GraphicsInfo.api !== GraphicsInfo.Software
    cached: true
  }
  Cover {
    id: cover
    width: Math.min(header.width, header.landscape ? (header.stacked ? header.width :
      Math.min(header.width*0.44,header.size*aspect)) : header.size)
    height: header.landscape ? width/Math.min(aspect,2.4) : width
    x: header.stacked ? (header.width-width)/2 : 0
    y: header.stacked ? 0 : Math.round((header.height-height)/2)
    radius: Style.space(header.tokens.nativeStyle ? 1 : header.stacked ? 15 : 12)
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
  Item {
    id: info
    x: header.stacked ? 0 : cover.width+header.gap
    width: Math.max(0,header.width-x)
    height: source.height + Style.space(10) + title.height + artist.height + album.height
    y: header.stacked ? cover.height+header.gap : Math.round((header.height-height)/2)
    activeFocusOnTab: !header.preview
    Accessible.name: header.details
    Accessible.role: Accessible.StaticText
    HoverHandler { id: hover }
    Controls.ToolTip.visible: (hover.hovered || activeFocus) && !!header.details
    Controls.ToolTip.text: header.details.replace(/&/g,"&amp;").replace(/</g,"&lt;")
    Controls.ToolTip.delay: 350
    Row {
      id: source
      spacing: Style.space(6)
      height: Style.space(header.tokens.nativeStyle ? 13 : 12)
      x: header.stacked ? (info.width-width)/2 : 0
      Rectangle {
        width: Style.space(6)
        height: width
        radius: width/2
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
        color: header.readable(header.row?.playing ? header.tokens.accent : header.tokens.dim, header.stacked ? 0.12 : header.tokens.light ? 0.24 : 0.36)
        text: [header.row?.source || header.unknown, header.strings?.t(header.row?.playing ? "playing" : "paused"),
          header.pinned && header.strings?.t("pinState")].filter(Boolean).join(" · ")
      }
    }
    Label {
      id: title
      y: source.height+Style.space(5)
      width: parent.width
      horizontalAlignment: header.stacked ? Text.AlignHCenter : Text.AlignLeft
      font.family: header.family
      readonly property int titleSize: Style.space(header.tokens.nativeStyle || header.preview ? 14 : header.stacked ? 20 : 19)
      font.bold: true
      font.pixelSize: titleSize
      font.letterSpacing: -0.025*titleSize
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
      y: title.y+title.height+Style.space(5)
      width: parent.width
      height: text ? Style.space(header.tokens.nativeStyle ? 18 : header.stacked ? 19 : 20) : 0
      horizontalAlignment: title.horizontalAlignment
      font.family: header.family
      font.pixelSize: Style.space(header.tokens.nativeStyle ? 12 : 13)
      color: header.readable(header.tokens.dim,header.stacked ? 0.08 : 0.26)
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
