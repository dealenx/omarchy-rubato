pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Ui as Ui
import qs.Commons
import "ui" as Rubato
import "media/SessionModel.js" as Model

Ui.BarWidget {
  id: root
  moduleName: "io.github.nsumbadze.rubato"
  readonly property var mediaService: bar?.shell?.serviceFor(moduleName) ?? null
  readonly property var session: mediaService?.current ?? null
  readonly property var window: QsWindow.window
  property var registered: null
  onMediaServiceChanged: {
    registered?.unregister(root)
    registered = mediaService
    registered?.register(root)
  }
  readonly property var prefs: mediaService?.prefs.bar ?? ({})
  readonly property var geometry: prefs.monitorOverrides?.[window?.screen?.name] ?? prefs
  readonly property int budget: Math.min(Style.space(Math.max(32, Math.min(480, Number(geometry.maxWidth) || 260))),
    Math.floor((window?.screen?.width || 1920) / 7))
  readonly property string mode: Model.mode(geometry.mode, budget / Style.space(100) * 100, vertical)
  readonly property bool full: mode === "full"
  readonly property bool opened: !!mediaService && mediaService.panelOwner === root
  readonly property alias labelItem: label
  readonly property alias panel: popup.item
  property bool popoutSwitchClosing: false

  function close() {
    if (opened) mediaService.panelOwner = null
    if (bar) bar.hideTooltip(root)
  }
  function closeForPopoutSwitch() {
    popoutSwitchClosing = true
    close()
    popoutSwitchClosing = false
  }
  property bool requestingSettings: false
  function openSettings() {
    if (!mediaService || mediaService.locked) return
    requestingSettings = true
    open()
    if (panel?.loadedContent) panel.loadedContent.configuring = true
    requestingSettings = false
  }
  function open() {
    if (mediaService && (session || requestingSettings) && bar && !bar.sessionLocked) {
      popup.active = true
      if (popup.item) mediaService.panelOwner = root
    }
  }
  function togglePanel() { if (opened) close(); else open() }

  onSessionChanged: if (!session && !panel?.loadedContent?.configuring) close()
  onVisibleChanged: if (!visible) close()
  Component.onDestruction: registered?.unregister(root)
  visible: requestingSettings || (opened && !!panel?.loadedContent?.configuring)
    || (!!session && (session.playing || prefs.showPaused !== false))
  implicitWidth: !visible ? 0 : mode === "icon" ? barSize : budget
  implicitHeight: visible ? barSize : 0
  Behavior on implicitWidth {
    enabled: root.visible && !root.vertical && root.implicitWidth < root.budget
    NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
  }
  clip: true

  Timer { id: wheelGuard; interval: 240 }
  MouseArea {
    id: hit
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    property var pressedSession
    onPressed: pressedSession = root.session
    onClicked: mouse => {
      if (root.bar?.traySectionDragActive) return
      if (mouse.button === (root.prefs.primaryAction === "panel" ? Qt.LeftButton : Qt.RightButton)) root.togglePanel()
      else root.mediaService?.dispatch(pressedSession, mouse.button === Qt.MiddleButton ? "next" : "playPause")
    }
    onEntered: {
      // The host tooltip owns its Text format. Strip markup delimiters.
      if (root.session) root.bar?.showTooltip(root, root.session.label.replace(/</g, "‹").replace(/>/g, "›"))
    }
    onExited: root.bar?.hideTooltip(root)
    onWheel: wheel => {
      if (wheel.modifiers || root.prefs.wheelAction === "none" || !wheel.angleDelta.y) {
        wheel.accepted = false
        return
      }
      if (Math.abs(wheel.angleDelta.y) < 80 || wheelGuard.running) return
      wheelGuard.start()
      root.mediaService?.dispatch(root.session, wheel.angleDelta.y > 0 ? "previous" : "next")
    }
  }

  component BarAction: Rubato.Label {
    required property string action
    Layout.preferredWidth: Style.space(20)
    Layout.fillHeight: true
    font.family: root.bar?.fontFamily ?? Style.font.family
    color: root.bar?.barForeground ?? "transparent"
    horizontalAlignment: Text.AlignHCenter
    opacity: tap.containsMouse ? 0.65 : 1
    Accessible.role: Accessible.Button
    Accessible.name: catalog.t(action === "playPause" ? (root.session?.playing ? "pause" : "play") : action)
    Accessible.onPressAction: root.mediaService?.dispatch(root.session, action)
    MouseArea {
      id: tap
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      hoverEnabled: true
      property var targetRow
      onPressed: targetRow = root.session
      onClicked: root.mediaService?.dispatch(targetRow, parent.action)
    }
  }

  Translations { id: catalog; directory: Qt.resolvedUrl("i18n") }
  RowLayout {
    anchors.fill: parent
    anchors.leftMargin: root.mode === "icon" ? 0 : Style.space(5)
    anchors.rightMargin: anchors.leftMargin
    spacing: Style.space(4)
    BarAction {
      visible: root.full && !!root.mediaService?.allowed("previous")
      action: "previous"
      text: "󰒮"
    }
    BarAction {
      visible: root.full && !!root.mediaService?.allowed("playPause")
      action: "playPause"
      text: root.session?.playing ? "󰏤" : "󰐊"
    }
    BarAction {
      visible: root.full && !!root.mediaService?.allowed("next")
      action: "next"
      text: "󰒭"
    }
    Rubato.Cover {
      source: root.mediaService?.artwork.image ?? ""
      visible: root.full || root.mode === "artwork"
      Layout.preferredWidth: Math.min(root.barSize - 4, Style.space(20))
      Layout.preferredHeight: Layout.preferredWidth
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePanel()
      }
    }
    Rubato.Label {
      id: label
      Layout.fillWidth: true
      Layout.minimumWidth: 0
      color: root.bar?.barForeground ?? "transparent"
      font.family: root.bar?.fontFamily ?? Style.font.family
      horizontalAlignment: root.mode === "icon" ? Text.AlignHCenter : Text.AlignLeft
      text: {
        if (!root.session) return ""
        const mark = root.session.playing ? "♫" : "Ⅱ"
        if (root.mode === "icon") return mark
        return (root.full ? "" : mark + "  ") + (root.mediaService?.selection.pinned ? "◆ " : "") + root.session.label
      }
      Accessible.name: root.session?.label ?? ""
    }
  }

  Loader {
    id: popup
    active: false
    source: "ui/Popup.qml"
    onLoaded: item.widget = root
  }
}
