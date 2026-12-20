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
  readonly property var row: service?.current ?? null
  readonly property var player: row?.player ?? null
  readonly property bool dynamic: service?.prefs.appearance.colorMode === "dynamic" && !!service?.artwork.image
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
      sources.sync()
      sources.forceActiveFocus()
    } else {
      sources.order = []
      if (showing && canChoose && !mixing && !configuring) picker.forceActiveFocus()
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
  onMixingChanged: if (mixing) choosing = false
  Tokens {
    id: tokens
    preset: root.service?.prefs.appearance.preset ?? "fusion"
    accent: root.service?.artwork.accent ?? Commons.Color.accent
    Behavior on accent { ColorAnimation { duration: Style.duration(180) } }
  }
  function back() {
    if (configuring) preferences.item?.back()
    else if (mixing) mixing = false
    else if (choosing) choosing = false
    else dismiss()
  }
  signal dismiss()
  implicitHeight: configuring ? preferences.item?.implicitHeight ?? 0 : mixing ? audioPage.implicitHeight : body.implicitHeight
  onShowingChanged: if (!showing) { choosing = false; mixing = false; configuring = false }
  Keys.onEscapePressed: back()
  Keys.onSpacePressed: if (!mixing && !configuring) service?.dispatch(row, "playPause")
  Keys.onPressed: event => {
    if (mixing || configuring) return
    if (event.key === Qt.Key_P) service?.select(row, "pin")
    else if (event.key === Qt.Key_S && canChoose) {
      if (!event.isAutoRepeat) choosing = !choosing
    }
    else if (event.key === Qt.Key_M && service?.prefs.audio.showMixer) mixing = true
    else return
    event.accepted = true
  }

  component Tool: Ui.Button {
    required property string title
    focusable: true
    tooltipText: title
    Accessible.name: title
    Accessible.role: Accessible.Button
    Accessible.onPressAction: clicked()
    foreground: Commons.Color.popups.text
    radius: tokens.radius
  }

  component Action: Ui.Button {
    property var captured: null
    TapHandler {
      acceptedButtons: Qt.LeftButton
      onPressedChanged: if (pressed) parent.captured = root.row
    }
    Keys.onPressed: event => { captured = null; event.accepted = false }
    required property string action
    focusable: true
    visible: !!root.service?.allowed(action)
    horizontalPadding: Style.space(4)
    implicitWidth: tokens.nativeStyle ? Style.space(38) : tokens.button
    implicitHeight: tokens.button
    radius: tokens.minimal ? height / 2 : tokens.radius
    iconSize: tokens.nativeStyle ? Style.font.icon : Style.space(19)
    accent: tokens.accent
    foreground: Commons.Color.popups.text
    tooltipText: root.strings.t(action === "playPause" ? (root.row?.playing ? "pause" : "play") : action)
    Accessible.name: tooltipText
    Accessible.role: Accessible.Button
    Accessible.onPressAction: clicked()
    onClicked: {
      root.service?.dispatch(captured || root.row, action)
      captured = null
    }
  }

  Rectangle {
    anchors.fill: parent
    radius: tokens.radius
    color: Qt.alpha(tokens.accent, root.dynamic && !tokens.nativeStyle ? 0.065 : 0)
    Behavior on color { ColorAnimation { duration: Style.duration(220) } }
  }
  Flickable {
    id: viewport
    anchors.fill: parent
    contentWidth: width
    contentHeight: root.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    function fitChooser() {
      if (root.choosing) contentY = Math.max(0, contentHeight - height)
      else if (contentHeight <= height) contentY = 0
    }
    onHeightChanged: fitChooser()
    onContentHeightChanged: fitChooser()
    Loader {
      id: preferences
      active: root.configuring
      visible: active
      width: parent.width
      sourceComponent: SettingsView {
        service: root.service
        strings: root.strings
        onDone: root.configuring = false
      }
    }
    Column {
      id: audioPage
      width: parent.width
      visible: root.mixing
      spacing: tokens.gap
      Ui.Button {
        width: parent.width
        text: root.strings.t("back")
        iconText: "󰁍"
        focusable: true
        onClicked: root.mixing = false
      }
      Mixer { audio: root.service?.audio ?? null; strings: root.strings }
    }
    Column {
      id: body
      width: parent.width
      visible: !root.mixing && !root.configuring
      spacing: tokens.gap

      TrackHeader {
        id: trackHeader
        onCoverClicked: {
          root.configuring = true
          if (root.settingsPage) root.settingsPage.page = "appearance"
        }
        width: parent.width
        tokens: root.visuals
        row: root.row
        artwork: root.service?.artwork ?? null
        unknown: root.strings.t("unknown")
      }

      SeekBar {
        id: progress
        accent: root.dynamic ? tokens.accent : Commons.Color.accent
        width: parent.width
        service: root.service
        strings: root.strings
        showing: root.showing && !root.mixing && !root.configuring
      }

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(8)
        Action { action: "shuffle"; iconText: "󰒟"; selected: !!root.player?.shuffle }
        Action { action: "previous"; iconText: Commons.I18n.rightToLeft ? "󰒭" : "󰒮" }
        Action {
          action: "playPause"
          iconText: root.row?.playing ? "󰏤" : "󰐊"
          iconSize: Style.space(tokens.nativeStyle ? 22 : 26)
          selected: tokens.nativeStyle
          background: tokens.minimal && !root.dynamic ? Commons.Color.popups.text : tokens.accent
          foreground: tokens.nativeStyle || hot || activeFocus ? Commons.Color.popups.text : Commons.Color.popups.background
        }
        Action { action: "next"; iconText: Commons.I18n.rightToLeft ? "󰒮" : "󰒭" }
        Action {
          action: "repeat"
          iconText: root.player?.loopState === MprisLoopState.Track ? "󰑘" : "󰑖"
          selected: !!root.player?.loopState
        }
      }
      Label {
        width: parent.width
        visible: !root.player?.canControl
        text: root.strings.t("unavailable")
      }
      RowLayout {
        width: parent.width
        spacing: Style.space(2)
        Tool {
          title: root.strings.t(root.service?.selection.pinned ? "unpin" : "pin")
          selected: !!root.service?.selection.pinned
          iconText: "󰐃"
          onClicked: root.service.select(root.row, "pin")
        }
        Tool {
          visible: !!root.player?.canRaise
          title: root.strings.t("raise")
          iconText: "󰏌"
          onClicked: root.service.dispatch(root.row, "raise")
        }
        Tool {
          Layout.fillWidth: true
          Layout.minimumWidth: 0
          visible: !!root.service?.prefs.audio.showMixer
          title: root.strings.t("mixer")
          onClicked: root.mixing = true
          Label {
            anchors.fill: parent
            anchors.leftMargin: Style.space(10)
            anchors.rightMargin: Style.space(10)
            horizontalAlignment: Text.AlignHCenter
            text: root.service?.audio.output || root.strings.t("mixer")
          }
        }
        Tool {
          title: root.strings.t("settings")
          iconText: "󰒓"
          onClicked: root.configuring = true
        }
      }
      Ui.Button {
        width: parent.width
        focusable: true
        visible: root.service?.prefs.interruption.mode !== "disabled" && !!root.row?.browser && root.row.playing
        text: root.strings.t("handoff")
        onClicked: root.service.handoff()
      }
      Column {
        width: parent.width
        visible: !!root.service?.held.length
        Label {
          width: parent.width
          text: root.strings.t("held").arg(root.service?.held[0]?.source ?? "")
        }
        Row {
          Ui.Button { focusable: true; text: root.strings.t("keep"); onClicked: root.service.resetAutomation() }
          Ui.Button { focusable: true; text: root.strings.t("resumeNow"); onClicked: root.service.resumeVictim(root.service.held[0]) }
        }
      }
      Ui.Button {
        id: picker
        visible: (root.service?.sessions.length ?? 0) > 1
        width: parent.width
        focusable: true
        text: root.canChoose ? root.strings.t("sources") + " (" + root.service.sessions.length + ")"
          : root.strings.t("pinned")
        enabled: root.canChoose
        iconText: root.choosing ? "󰅃" : "󰅀"
        Accessible.name: text
        Accessible.role: Accessible.Button
        Accessible.onPressAction: if (enabled) clicked()
        onClicked: root.choosing = !root.choosing
      }
      ListView {
        id: sources
        width: parent.width
        visible: root.choosing && root.canChoose
        readonly property var rows: root.choosing ? root.service?.sessions ?? [] : []
        readonly property int rowHeight: Math.max(Style.space(52), Style.font.body + Style.font.bodySmall + Style.space(20))
        height: Math.min(count, 4) * rowHeight
        clip: true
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
        delegate: Ui.Button {
          id: sourceButton
          required property int modelData
          readonly property var session: sources.rows.find(r => r.id === modelData)
          readonly property string sourceName: session?.source || root.strings.t("unknown")
          readonly property string statusText: root.strings.t(session?.playing ? "playing" : "paused")
          width: sources.width
          height: sources.rowHeight
          radius: tokens.radius
          selected: modelData === root.row?.id
          hasCursor: sources.activeFocus && ListView.isCurrentItem
          Accessible.name: [sourceName, session?.label, statusText].filter(Boolean).join(", ")
          Accessible.role: Accessible.Button
          Accessible.selected: selected
          Accessible.onPressAction: clicked()
          onClicked: sources.choose(modelData)
          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Style.space(12)
            anchors.rightMargin: Style.space(12)
            spacing: Style.space(10)
            Label {
              text: sourceButton.selected ? "󰄬" : ""
              Layout.preferredWidth: Style.space(18)
              color: tokens.accent
              font.pixelSize: Style.font.icon
            }
            ColumnLayout {
              Layout.fillWidth: true
              Layout.minimumWidth: 0
              spacing: Style.space(2)
              Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                font.family: trackHeader.family
                font.weight: Font.DemiBold
                text: sourceButton.session?.title || sourceButton.sourceName
              }
              Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                font.family: trackHeader.family
                font.pixelSize: Style.font.bodySmall
                visible: text.length > 0
                opacity: 0.8
                text: [sourceButton.session?.title ? sourceButton.sourceName : "",
                  sourceButton.session?.artist].filter(Boolean).join(" · ")
              }
            }
            Label {
              text: sourceButton.statusText
              font.pixelSize: Style.font.bodySmall
              color: sourceButton.session?.playing ? tokens.accent : Commons.Color.popups.text
            }
          }
        }
      }
    }
  }
}
