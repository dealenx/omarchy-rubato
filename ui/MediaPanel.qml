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
    onContentHeightChanged: if (contentHeight <= height) contentY = 0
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
        image: root.service?.artwork.image ?? ""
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
        visible: (root.service?.sessions.length ?? 0) > 1
        width: parent.width
        focusable: true
        text: root.strings.t(root.service?.selection.pinned ? "pinned" : "sources")
        enabled: !root.service?.selection.pinned
        iconText: root.choosing ? "󰅃" : "󰅀"
        onClicked: root.choosing = !root.choosing
      }
      ListView {
        id: sources
        width: parent.width
        visible: root.choosing && count > 1
        height: Math.min(count, 4) * Style.space(36)
        clip: true
        model: root.service?.sessions ?? []
        activeFocusOnTab: true
        Keys.onReturnPressed: if (currentItem) currentItem.clicked()
        delegate: Ui.Button {
          id: sourceButton
          required property var modelData
          width: sources.width
          height: Style.space(36)
          selected: modelData.player === root.player
          hasCursor: sources.activeFocus && ListView.isCurrentItem
          Accessible.name: modelData.source || modelData.label
          onClicked: {
            if (root.service.select(modelData)) root.choosing = false
            root.forceActiveFocus()
          }
          Label {
            anchors.fill: parent
            anchors.margins: Style.space(6)
            text: (sourceButton.modelData.playing ? "♫  " : "Ⅱ  ") + (sourceButton.modelData.source || root.strings.t("unknown"))
              + (sourceButton.modelData.title ? " · " + sourceButton.modelData.title : "")
          }
        }
      }
    }
  }
}
