pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui

FocusScope {
  id: root
  required property var service
  required property var strings
  required property bool showing
  property bool closing: false
  readonly property var row: service?.current ?? null
  readonly property var player: row?.player ?? null
  readonly property alias visuals: tokens
  readonly property alias header: trackHeader
  readonly property alias seek: progress
  readonly property alias settingsPage: preferences.item
  property bool choosing: false
  readonly property alias playerList: sources
  readonly property bool canChoose: (service?.sessions.length ?? 0) > 1 && !service?.selection.pinned
  onCanChooseChanged: if (!canChoose) choosing = false
  onChoosingChanged: {
    if (choosing) {
      mixing = false
      configuring = false
      sources.sync()
      sources.forceActiveFocus()
    } else {
      sources.order = []
      if (showing && canChoose && !mixing && !configuring) root.forceActiveFocus()
    }
  }
  property bool mixing: false
  property bool configuring: false
  onConfiguringChanged: {
    if (configuring) {
      // The settings IPC can arrive while any panel page is open.
      mixing = false
      choosing = false
    } else if (showing && !row) dismiss()
  }
  onMixingChanged: if (mixing) { choosing = false; configuring = false }
  Tokens { id: tokens; service: root.service }
  signal dismiss()
  readonly property bool drawer: choosing || mixing || configuring
  readonly property string pageKey: configuring ? "settings/"+(settingsPage?.page || "") :
    mixing ? "mixer" : choosing ? "players" : ""
  readonly property string trackKey: JSON.stringify([row?.id,row?.track])
  onTrackKeyChanged: if (showing && tokens.motion) trackIn.restart()
  onPageKeyChanged: if (!drawer) { viewport.contentY=0 } else if (showing) {
    if (tokens.motion) drawerIn.restart()
    viewport.follow = true
    Qt.callLater(viewport.reveal)
    // The focused control may have just been hidden with its page.
    Qt.callLater(function() { if (root.showing && !root.activeFocus) root.forceActiveFocus() })
  }
  function openSettings(page) {
    if (!configuring) {
      configuring = true
      settingsPage.direct = true
    }
    settingsPage.confirmation = ""
    settingsPage.page = page
  }
  onClosingChanged: if (!showing && !closing) clearPage()
  enabled: showing
  onShowingChanged: if (!showing) {
    if (settingsPage) {
      settingsPage.confirmation = ""
      settingsPage.deleteTarget = ""
    }
    clearPage()
  }
  function clearPage() {
    trackIn.stop()
    drawerIn.stop()
    trackPhase = drawerPhase = 1
    choosing = mixing = configuring = false
  }
  implicitHeight: body.implicitHeight + tokens.vertical*2
  function back() {
    if (configuring) settingsPage?.back()
    else if (mixing) mixing = false
    else if (choosing) choosing = false
    else dismiss()
  }
  function shortcut(key, modifiers) {
    if (!showing || !service || modifiers & (Qt.ControlModifier|Qt.AltModifier|Qt.MetaModifier)) return false
    const shift = modifiers & Qt.ShiftModifier
    if (key === Qt.Key_Escape) back()
    else if (key === Qt.Key_B) dismiss()
    else if (settingsPage?.confirmation) return false
    else if (key === Qt.Key_Question) {
      openSettings("shortcuts")
    } else if (!row) return false
    else if (key === Qt.Key_P) service.select(row,"pin")
    else if (key === Qt.Key_S && canChoose) choosing = !choosing
    else if (key === Qt.Key_M) {
      if (!shift) service.adjustVolume(0)
      else if (service.prefs.audio.showMixer) mixing = !mixing
    }
    else if (key === Qt.Key_K || key === Qt.Key_Space) service.dispatch(row,"playPause")
    else if (key === Qt.Key_Up || key === Qt.Key_Down) service.adjustVolume(key === Qt.Key_Up ? 0.05 : -0.05)
    else if (key === Qt.Key_Left || key === Qt.Key_Right) {
      const d = key === Qt.Key_Left ? -1 : 1
      if (shift) service.dispatch(row,d<0?"previous":"next")
      else service.dispatch(row,"seek",progress.position+d*service.prefs.playback.seekStepSeconds)
    } else if ((key >= Qt.Key_1 && key <= Qt.Key_9) || key === Qt.Key_Exclam || key === Qt.Key_At) {
      const i = key === Qt.Key_Exclam ? 0 : key === Qt.Key_At ? 1 : key-Qt.Key_1
      const target = choosing ? sources.rows.find(r=>r.id===sources.order[i]) : service.sessions[i]
      if (target && shift) service.transferTo(target)
      else if (target) service.select(target)
    } else return false
    return true
  }
  Keys.onPressed: event => {
    const focusItem = root.Window.window?.activeFocusItem
    if (focusItem instanceof TextInput || focusItem instanceof TextEdit) return
    if (event.isAutoRepeat && ![Qt.Key_Left,Qt.Key_Right,Qt.Key_Up,Qt.Key_Down].includes(event.key)) return
    event.accepted = shortcut(event.key,event.modifiers)
  }

  property real trackPhase: 1
  property real drawerPhase: 1
  component Enter: NumberAnimation {
    target: root
    from: 0; to: 1
    duration: tokens.duration
    easing.type: Easing.Bezier
    easing.bezierCurve: [0.2,0.75,0.25,1,1,1]
  }
  Enter { id: trackIn; property: "trackPhase" }
  Enter { id: drawerIn; property: "drawerPhase" }
  Rectangle {
    anchors.fill: parent
    radius: tokens.radius
    color: tokens.bg
  }
  Loader {
    anchors.fill: parent
    active: (root.showing || root.closing) && tokens.wash && (root.configuring || !trackHeader.hero) && !!root.service?.artwork.image
    opacity: root.trackPhase
    clip: true
    sourceComponent: Wash {
      theme: tokens
      image: root.service?.artwork.image ?? ""
      shift: (1-root.trackPhase)*Style.space(5)
    }
  }
  Rectangle {
    anchors.fill: parent
    radius: tokens.radius
    color: "transparent"
    border.width: tokens.frame
    border.color: tokens.frameColor
  }

  Flickable {
    id: viewport
    x: tokens.inset
    y: tokens.vertical
    width: Math.max(0,parent.width-2*x)
    height: Math.max(0,parent.height-2*y)
    contentHeight: body.implicitHeight
    contentWidth: width
    boundsBehavior: Flickable.StopAtBounds
    // The Fusion cover reaches the frame. Clip only what has to scroll.
    clip: contentHeight > height + 1
    function ensureFocus(item) {
      if (!item || !root.showing || !item.visible || height >= contentHeight) return
      const pos = item.mapToItem(body,0,0)
      follow = false
      if (pos.y < contentY) contentY = Math.max(0,pos.y)
      else if (pos.y+item.height > contentY+height) contentY = Math.min(contentHeight-height,pos.y+item.height-height)
    }
    Connections {
      target: root.Window.window
      function onActiveFocusItemChanged() {
        const item = root.Window.window?.activeFocusItem
        for (let node=item; node; node=node.parent) {
          if (node===body) { viewport.ensureFocus(item); break }
        }
      }
    }
    function reveal() {
      contentY = root.drawer ? Math.max(0,Math.min(extra.y,contentHeight-height)) : 0
    }
    // Follow a newly opened page while it lays out. Once the user scrolls,
    // height changes may only clamp the position.
    property bool follow: true
    onMovementStarted: follow = false
    function settle() {
      if (follow) reveal()
      else contentY = Math.max(0,Math.min(contentY,contentHeight-height))
    }
    onHeightChanged: settle()
    onContentHeightChanged: settle()
    Column {
      id: body
      width: parent.width
      Column {
        visible: !!root.row && !root.configuring
        width: parent.width
        TrackHeader {
          id: trackHeader
          width: parent.width
          tokens: root.visuals
          row: root.row
          artwork: root.showing || root.closing ? root.service?.artwork ?? null : null
          unknown: root.strings.t("unknown")
          strings: root.strings
          pinned: !!root.service?.selection.pinned
          opacity: root.trackPhase
          transform: Translate { y: (1-root.trackPhase)*Style.space(5) }
          onCoverClicked: root.openSettings("appearance")
          onSwipe: (captured,action) => root.service?.dispatch(captured,action)
        }
        Item { width: 1; height: Style.space(13) }
        SeekBar {
          id: progress
          theme: tokens
          width: parent.width
          service: root.service
          strings: root.strings
          showing: root.showing
          inViewport: viewport.contentY < y+height && viewport.contentY+viewport.height > y
        }
        Item { width: 1; height: Style.space(tokens.nativeStyle?5:9) }
        Transport {
          theme: tokens
          strings: root.strings
          anchors.horizontalCenter: parent.horizontalCenter
          height: tokens.button
          scale: Math.min(1, parent.width / Math.max(1, implicitWidth))
          spacing: Math.max(0,Math.min(Style.space(tokens.nativeStyle?7:15),(parent.width-tokens.button-Style.space(128))/4))
        }
        Label {
          visible: !root.player?.canControl
          width: parent.width
          font.family: tokens.family
          color: tokens.dim
          text: root.strings.t("unavailable")
        }
        Item { width: 1; height: Style.space(tokens.nativeStyle?9:15) }
        Rectangle { width: parent.width; height: 1; color: tokens.line }
        Item { width: 1; height: Style.space(9) }
        RowLayout {
          width: parent.width
          spacing: Style.space(3)
          component Footer: ActionButton {
            theme: tokens
            ink: selected ? tokens.accent : tokens.dim
          }
          Footer {
            id: picker
            Layout.minimumWidth: 0
            text: root.strings.t("players")+" ("+(root.service?.sessions.length ?? 0)+")"
            trailing: root.choosing ? "up" : "down"
            selected: root.choosing
            hint: root.service?.selection.pinned ? root.strings.t("pinned") : root.strings.t("sources")
            onClicked: {
              if (root.canChoose) root.choosing=!root.choosing
              else root.service.inform(root.service.selection.pinned?"pinned":"onePlayer")
            }
          }
          Item { Layout.fillWidth: true }
          Footer {
            icon: "pin"
            selected: !!root.service?.selection.pinned
            hint: root.strings.t(selected?"unpin":"pin")
            onClicked: root.service.select(root.row,"pin")
          }
          Item { Layout.fillWidth: true }
          Footer {
            icon: "mix"
            text: root.strings.t("mixer")
            visible: !!root.service?.prefs.audio.showMixer
            selected: root.mixing
            onClicked: root.mixing=!root.mixing
          }
          Item { Layout.fillWidth: true }
          Footer {
            icon: "settings"
            selected: root.configuring
            hint: root.strings.t("settings")
            onClicked: root.configuring=!root.configuring
          }
        }
        ActionButton {
          theme: tokens
          width: parent.width
          visible: root.service?.prefs.interruption.mode !== "disabled" && !!root.row?.browser && root.row.playing
          text: root.strings.t("handoff")
          onClicked: root.service.handoff()
        }
        Column {
          width: parent.width
          visible: !!root.service?.held.length
          Label {
            width: parent.width
            font.family: tokens.family
            color: tokens.dim
            text: root.strings.t("held").arg(root.service?.held[0]?.source ?? "")
          }
          Row {
            ActionButton { theme: tokens; text: root.strings.t("keep"); onClicked: root.service.resetAutomation() }
            ActionButton { theme: tokens; text: root.strings.t("resumeNow"); onClicked: root.service.resumeVictim(root.service.held[0]) }
          }
        }
        Label {
          visible: !!root.service?.feedback
          font.family: tokens.family
          color: tokens.dim
          width: parent.width
          maximumLineCount: 3
          wrapMode: Text.Wrap
          text: visible ? root.strings.t(root.service.feedback) : ""
        }
      }
      Column {
        id: extra
        width: parent.width
        visible: root.drawer
        opacity: root.drawerPhase
        transform: Translate { y: (root.drawerPhase-1)*Style.space(6) }
        Item { width: 1; height: Style.space(10); visible: !!root.row && !root.configuring }
        Rectangle { width: parent.width; height: 1; color: tokens.line; visible: !!root.row && !root.configuring }
        Item { width: 1; height: Style.space(14); visible: !!root.row && !root.configuring }
        Loader {
          id: preferences
          active: root.configuring
          visible: active
          width: parent.width
          sourceComponent: SettingsView {
            service: root.service
            theme: tokens
            strings: root.strings
            onDone: root.configuring=false
          }
        }
        Mixer { visible: root.mixing; theme: tokens; audio: root.service?.audio ?? null; strings: root.strings }
        Column {
          visible: root.choosing
          width: parent.width
          Label {
            width: parent.width
            font.family: tokens.family
            font.pixelSize: Style.space(14)
            font.bold: true
            color: tokens.fg
            text: root.strings.t("players")
          }
          Label {
            width: parent.width
            height: Style.space(30)
            font.family: tokens.family
            color: tokens.dim
            text: root.strings.t(root.service?.prefs.playback.follow?"autoFollow":"manualFollow")
          }
          ListView {
            id: sources
            width: parent.width
            visible: root.choosing
            readonly property var rows: root.choosing ? root.service?.sessions ?? [] : []
            height: Math.min(count,4)*Style.space(58)
            clip: true
            function nameOf(row) {
              if (!row) return ""
              const label = row.source || root.strings.t("unknown")
              const same = order.filter(id=>rows.find(r=>r.id===id)?.source===row.source)
              return same.length > 1 ? label+" ("+(same.indexOf(row.id)+1)+")" : label
            }
            property var order: []
            model: order
            // Keep the cursor on the same instance when playback reorders sessions.
            function sync() {
              const ids = rows.map(r => r.id)
              const cursor = order[currentIndex] ?? root.row?.id
              const next = order.filter(id => ids.includes(id)).concat(ids.filter(id => !order.includes(id)))
              if (next.length === order.length && next.every((id, i) => id === order[i])) return
              order = next
              currentIndex = next.includes(cursor) ? next.indexOf(cursor) : next.indexOf(root.row?.id)
            }
            onRowsChanged: if (root.choosing) sync()
            function choose(id) {
              if (!root.choosing || !root.canChoose) return
              const target = rows.find(r => r.id === id)
              if (target && root.service.select(target)) root.choosing = false
            }
            activeFocusOnTab: true
            Keys.onReturnPressed: choose(order[currentIndex])
            Keys.onEnterPressed: choose(order[currentIndex])
            Keys.onSpacePressed: choose(order[currentIndex])
            delegate: RowLayout {
              id: entry
              required property int modelData
              readonly property var session: sources.rows.find(s=>s.id===modelData)
              width: sources.width
              height: Style.space(58)
              spacing: Style.space(6)
              ActionButton {
                theme: tokens
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredHeight: Style.space(52)
                selected: entry.modelData === root.row?.id
                focusable: false
                border.width: sources.activeFocus && sources.currentIndex === sources.order.indexOf(entry.modelData) ? 1 : 0
                hint: [entry.session?.source,entry.session?.label].join(" · ")
                onClicked: sources.choose(entry.modelData)
                Column {
                  anchors.centerIn: parent
                  width: parent.width-Style.space(16)
                  spacing: Style.space(2)
                  Label {
                    width: parent.width
                    font.family: tokens.family
                    font.pixelSize: Style.space(13)
                    color: parent.parent.selected ? tokens.accent : tokens.fg
                    text: (parent.parent.selected?"✓ ":"")+sources.nameOf(entry.session)+
                      " · "+root.strings.t(entry.session?.playing?"playing":"paused")
                  }
                  Label { width: parent.width; font.family: tokens.family; color: tokens.dim; text: entry.session?.title || entry.session?.artist || "" }
                }
              }
              ActionButton {
                theme: tokens
                visible: sources.count>2 && entry.modelData!==root.row?.id && !!root.row?.playing
                text: root.strings.t("transferShort")
                hint: root.strings.t("transfer").replace(/%[12]/g,k=>sources.nameOf(k==="%1"?entry.session:root.row))
                enabled: !!root.service?.canTransfer(entry.session)
                ink: theme.accent
                property var captured
                onPressed: captured=root.service.captureTransfer(entry.session)
                onClicked: root.service.transferTo(entry.session,captured)
              }
              ActionButton {
                theme: tokens
                Layout.preferredWidth: Style.space(30)
                enabled: !!entry.session?.player?.canTogglePlaying && !root.service?.transfer
                icon: entry.session?.playing?"pause":"play"
                hint: root.strings.t(icon)+" "+(entry.session?.source || "")
                property var captured
                onPressed: captured=entry.session
                onClicked: root.service.toggleSession(captured)
              }
            }
          }
          ActionButton {
            theme: tokens
            width: parent.width
            height: Style.space(34)
            readonly property var destination: sources.rows.find(r=>r.id===sources.order[sources.currentIndex] && r.id!==root.row?.id)
              ?? sources.rows.find(r=>r.id!==root.row?.id)
            visible: sources.count===2 && !!destination && !!root.row?.playing
            enabled: !!root.service?.canTransfer(destination)
            fill: theme.soft
            ink: theme.accent
            text: root.strings.t("transfer").replace(/%[12]/g, k => sources.nameOf(k==="%1" ? destination : root.row))
            property var captured
            onPressed: captured=root.service.captureTransfer(destination)
            onClicked: root.service.transferTo(destination,captured)
          }
        }
      }
    }
  }
}
