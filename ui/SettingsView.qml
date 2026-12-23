pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Ui as Ui
import qs.Commons
import qs.Commons as Commons

Column {
  id: root
  required property var service
  required property var strings
  required property Tokens theme
  property string tab: "look"
  property bool fromMore: false
  readonly property var prefs: service.prefs
  readonly property string app: service.current?.app || ""
  readonly property string screenName: service.panelOwner?.window?.screen?.name ?? ""
  readonly property var overrides: prefs.bar.monitorOverrides
  readonly property var screenLayout: overrides[screenName]
  property string page: ""
  property string confirmation: ""
  property string deleteTarget: ""
  property bool failed: false
  signal done()
  spacing: Style.space(6)

  function t(key) { return strings.t(key) }
  function back() {
    if (confirmation) confirmation = ""
    else if (page === "history") page = "privacy"
    else if (page && fromMore) { fromMore = false; page = "more" }
    else if (page) page = ""
    else done()
  }
  function write(group, key, value) {
    failed = !service.update(group, key, value)
  }
  function overrideLayout(key, value) {
    const copy = Object.assign({}, service.entry.bar?.monitorOverrides)
    if (key === "screen" && screenLayout) delete copy[screenName]
    else {
      const base = screenLayout || prefs.bar
      const next = Object.assign({},copy[screenName],{mode: base.mode, maxWidth: base.maxWidth})
      if (key !== "screen") next[key] = value
      copy[screenName] = next
    }
    write("bar", "monitorOverrides", copy)
  }
  function confirm() {
    switch (confirmation) {
      case "networkWarning": failed = !service.setArtwork("https"); break
      case "spotifyWarning": failed = !service.setArtwork("spotify"); break
      case "browserWarning": write("interruption", "browserTrigger", "sustained"); break
      case "historyWarning": failed = !service.setHistory("record"); break
      case "localWarning": write("privacy", "historyScope", "local"); break
      case "clearCovers": service.artwork.clearCache(); break
      case "clear": service.history.clear(""); break
      case "deleteApp": if (deleteTarget) service.history.clear(deleteTarget); break
    }
    confirmation = ""
  }
  function change(key, value) {
    if (page === "bar" && (key === "screen" || (screenLayout && ["maxWidth", "mode"].includes(key)))) {
      overrideLayout(key, value)
    } else if (key === "historyPolicy") {
      if (value === "record") confirmation = "historyWarning"
      else failed = !service.setHistory(value)
    } else if (key === "historyScope" && value === "local") confirmation = "localWarning"
    else if (key === "artworkPolicy") {
      if (value === "https") confirmation = "networkWarning"
      else if (value === "spotify") confirmation = "spotifyWarning"
      else failed = !service.setArtwork(value)
    }
    else if (key === "browserTrigger" && value === "sustained") confirmation = "browserWarning"
    else if (key === "applications") {
      const copy = Object.assign({},service.entry.priority?.applications)
      copy[app] = value
      write(page, key, copy)
    } else if (key === "excludedApplications") {
      const list = prefs[page].excludedApplications
      write(page, key, value ? list.concat([app]) : list.filter(v => v !== app))
    } else write(page, key, value)
  }
  function options() {
    const toggle = [false, true]
    const exclude = app ? [["excludedApplications", toggle]] : []
    switch (page) {
      case "appearance": return prefs.appearance.colorMode === "theme" ? [["artworkAccent", toggle]] : []
      case "bar": return [["mode", ["adaptive","icon","compact","artwork","full"]], ["maxWidth", [260,320,400,96,160,200]],
        ["showPaused", toggle], ["wheelAction", ["volume","track","none"]], ["middleAction",["mute","next"]], ["primaryAction", ["playPause","panel"]]]
        .concat(screenName ? [["screen", toggle]] : [])
      case "playback": return [["seekStepSeconds",[10,15,30,5]], ["selectionProtectionSeconds",[30,60,120,0,10]]]
      case "priority": return app ? [["applications",[0,1,2,3,-3,-2,-1]]].concat(exclude) : []
      case "interruption": return [["mode",["disabled","pause","resume"]], ["browserTrigger",["explicit","sustained"]],
        ["resumeDelayMs",[1500,2000,3000,5000,1000]]].concat(exclude)
      case "audio": return [["showMixer",toggle]]
      case "privacy": return [["historyPolicy", ["ask","record","never"]], ["historyScope", ["session","local"]],
        ["retentionDays",[14,30,60,90,1,7]], ["excludeBrowsers",toggle]].concat(exclude)
      default: return []
    }
  }
  function read(key) {
    if (key === "artworkPolicy") return service.artwork.policy
    if (key === "screen") return !!screenLayout
    if (key === "applications") return Number(prefs.priority.applications[app]) || 0
    if (key === "excludedApplications") return !!prefs[page]?.excludedApplications?.includes(app)
    if (screenLayout && page === "bar" && ["mode","maxWidth"].includes(key)) return screenLayout[key]
    return prefs[page]?.[key]
  }
  function display(v) {
    if (typeof v === "boolean") return t(v ? "on" : "off")
    if (typeof v === "number") return Commons.I18n.formatNumber(v)
    return t(String(v))
  }
  component Note: Label {
    width: parent.width
    maximumLineCount: 20
    wrapMode: Text.Wrap
    color: root.theme.dim
    font.family: root.theme.family
    lineHeightMode: Text.FixedHeight
    lineHeight: Style.space(18)
  }
  component Button: ActionButton {
    theme: root.theme
    width: parent.width
    focusable: true
    enabled: !root.prefs.future
  }
  component Choices: Column {
    id: group
    required property string key
    required property var values
    width: parent.width
    spacing: Style.space(4)
    Label { width: parent.width; text: root.t(group.key); font.bold: true; color: root.theme.fg; font.family: root.theme.family }
    RowLayout {
      width: parent.width
      spacing: Style.space(3)
      Repeater {
        model: group.values
        ActionButton {
          required property string modelData
          theme: root.theme
          Layout.fillWidth: true
          Layout.preferredWidth: 1
          Layout.minimumWidth: 0
          pad: Style.space(2)
          enabled: !root.prefs.future
          text: root.t(modelData)
          selected: root.read(group.key) === modelData
          ink: selected ? theme.accent : theme.fg
          Accessible.name: root.t(group.key) + " " + text
          Accessible.checked: selected
          onClicked: if (!selected) root.change(group.key, modelData)
        }
      }
    }
  }
  RowLayout {
    width: parent.width
    height: Style.space(root.theme.nativeStyle ? 40 : 36)
    Label {
      Layout.fillWidth: true
      Layout.minimumWidth: 0
      font.family: root.theme.family
      font.pixelSize: Style.space(14)
      font.bold: true
      text: root.t(root.page || "settings")
      color: root.theme.fg
    }
    ActionButton {
      theme: root.theme
      visible: !root.page && !root.confirmation
      text: root.t("more")
      ink: theme.dim
      onClicked: root.page="more"
    }
    ActionButton {
      theme: root.theme
      text: root.t(root.page || root.confirmation ? "back" : "done")
      textSize: Style.space(13)
      onClicked: root.back()
    }
  }
  Column {
    width: parent.width
    visible: !root.page && !root.confirmation
    spacing: Style.space(6)
    Rectangle {
      width: parent.width
      height: Style.space(34)
      radius: Style.space(9)
      color: root.theme.soft
      RowLayout {
        anchors.fill: parent
        anchors.margins: Style.space(3)
        spacing: Style.space(2)
        Repeater {
          model: ["look","controls","shortcuts"]
          ActionButton {
            required property string modelData
            theme: root.theme
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            Layout.fillHeight: true
            text: root.t(modelData)
            selected: root.tab===modelData
            fill: selected ? theme.bg : "transparent"
            ink: selected ? theme.accent : theme.fg
            onClicked: root.tab=modelData
          }
        }
      }
    }
    Item { width: 1; height: Style.space(1) }
    Repeater {
      model: root.page ? [] : root.tab==="look" ? [
        ["appearance","colorMode","colors"],["appearance","themeMode","lightTheme"],
        ["bar","compactBar"],["audio","showMixer","mixerShortcut"],["appearance","motion"]]
        : root.tab==="controls" ? [["playback","follow"],["playback","remaining"],
        ["playback","seekStepSeconds","step",[5,10,15,30]],["bar","wheelAction","barWheel",["volume","track","none"]],
        ["playback","swipe"]] : []
      Preference {
        required property var modelData
        readonly property string group: modelData[0]
        readonly property string key: modelData[1]
        theme: root.theme
        enabled: !root.prefs.future
        title: root.t(modelData[2] || key)
        value: key==="colorMode" ? root.prefs.appearance.colorMode==="dynamic" :
          key==="themeMode" ? theme.light : root.prefs[group][key]
        choices: modelData[3] || []
        format: v => key==="seekStepSeconds" ? root.display(v)+" "+root.t("seconds") :
          root.t(v==="track"?"tracks":v==="none"?"off":v)
        onEdited: next => root.write(group,key,key==="colorMode"?(next?"dynamic":"theme"):
          key==="themeMode"?(next===theme.systemLight?"system":next?"light":"dark"):next)
      }
    }
    Repeater {
      model: root.tab==="shortcuts" && !root.page ? [
        ["playPause","Space / K"],["seek","← / →"],["skip","Shift + ← / →"],["volume","↑ / ↓"],
        ["mute","M"],["selectPlayer","1 / 2"],["transferKey","Shift + 1 / 2"],["pin","P"],
        ["collapsePanel","B"],["close","Esc"]
      ] : []
      RowLayout {
        id: keyRow
        required property var modelData
        width: parent.width
        height: Style.space(25)
        Label {
          Layout.fillWidth: true
          Layout.minimumWidth: 0
          font.family: root.theme.family
          color: root.theme.fg
          text: root.t(keyRow.modelData[0])
        }
        Rectangle {
          implicitWidth: cap.implicitWidth+Style.space(14)
          implicitHeight: Style.space(22)
          radius: Style.space(5)
          border.color: root.theme.line
          color: root.theme.soft
          Label {
            id: cap
            anchors.centerIn: parent
            font.pixelSize: Style.space(11)
            color: root.theme.fg
            text: keyRow.modelData[1]
          }
        }
      }
    }
    Note {
      text: root.tab!=="shortcuts" ? root.t(root.tab==="look"?"lookHint":"controlHint") :
        [root.t("barWheel")+" · "+root.t(root.prefs.bar.wheelAction),
         root.t("middleAction")+" · "+root.t(root.prefs.bar.middleAction),
         root.t("swipe")+" · "+root.display(root.prefs.playback.swipe),
         root.t("players")+" · S",root.prefs.audio.showMixer ? root.t("mixer")+" · Shift+M" : ""].filter(Boolean).join("   ")
    }
  }
  Note {
    visible: root.failed || root.prefs.future || root.service.history.failed
    text: root.t(root.prefs.future ? "future" : root.failed ? "saveError" : "storageError")
  }
  Column {
    width: parent.width
    visible: !!root.confirmation
    Note { text: root.confirmation ? root.t(["clear","deleteApp"].includes(root.confirmation) ? "confirm" : root.confirmation) : "" }
    Button { text: root.t("cancel"); onClicked: root.confirmation = "" }
    Button { text: root.t(["clear","deleteApp","clearCovers"].includes(root.confirmation) ? "confirm" : "enable"); onClicked: root.confirm() }
  }
  Column {
    width: parent.width
    visible: !root.confirmation
    Repeater {
      model: root.page !== "more" ? [] : ["appearance","bar","playback","priority","interruption","audio","privacy","advanced"]
      Button {
        required property string modelData
        text: root.t(modelData)
        onClicked: { root.fromMore = true; root.page = modelData }
      }
    }
    Button {
      visible: root.page === "more" && !!root.service.current?.player?.canRaise
      text: root.t("raise")
      onClicked: root.service.dispatch(root.service.current,"raise")
    }
    Note {
      visible: ["priority","privacy","interruption"].includes(root.page)
      text: root.app || root.t("noPlayer")
    }
    Column {
      width: parent.width
      spacing: Style.space(12)
      visible: root.page === "appearance"
      Choices { key: "preset"; values: ["native", "minimal", "fusion"] }
      Choices { key: "themeMode"; values: ["system","light","dark"] }
      TrackHeader {
        width: parent.width
        visible: !!root.service.current && root.page === "appearance"
        preview: true
        tokens: root.theme
        row: root.service.current
        artwork: visible ? root.service.artwork : null
        unknown: root.t("unknown")
      }
      Choices { key: "artworkPolicy"; values: ["off", "local-safe", "spotify", "https"] }
      Note {
        text: root.t(root.service.artwork.status)
      }
      Button {
        text: root.t("retry")
        visible: root.service.artwork.failed
        onClicked: root.service.artwork.refresh(true)
      }
      Button {
        visible: root.service.artwork.policy === "off"
        enabled: !root.prefs.future && !root.service.artwork.busy
        text: root.t("clearCovers")
        onClicked: root.confirmation = "clearCovers"
      }
      Note {
        visible: root.service.artwork.policy === "off" && !!root.service.artwork.cacheStatus
        text: root.service.artwork.cacheStatus ? root.t(root.service.artwork.cacheStatus) : ""
      }
      Choices { key: "colorMode"; values: ["theme", "dynamic"] }
    }
    Repeater {
      model: root.options()
      Preference {
        required property var modelData
        readonly property string key: modelData[0]
        theme: root.theme
        enabled: !root.prefs.future
        title: root.t(key)
        value: root.read(key)
        choices: typeof value === "boolean" ? [] : modelData[1]
        format: v => root.display(v)
        onEdited: next => root.change(key,next)
      }
    }
    Note {
      visible: root.page === "interruption"
      text: root.t("duckWarning") + "\n" + root.t(root.prefs.interruption.mode === "resume" ? "automationWarning" : "browserNote")
    }
    Button {
      visible: !!root.prefs[root.page]?.excludedApplications?.length
      text: root.t("removeExclusions")
      onClicked: root.write(root.page, "excludedApplications", [])
    }
    Button {
      visible: root.page === "playback"
      text: root.t("reset")
      onClicked: {
        root.write("playback","follow",true)
        root.service.select(root.service.current, "auto")
      }
    }
    Button {
      visible: root.page === "privacy" && !!root.app
      text: root.t("deleteApp")
      onClicked: { root.deleteTarget = root.app; root.confirmation = "deleteApp" }
    }
    Button {
      visible: root.page === "privacy"
      text: root.t("clear")
      onClicked: root.confirmation = "clear"
    }
    Button {
      visible: root.page === "privacy" && root.prefs.privacy.historyEnabled
      text: root.t("history")
      onClicked: root.page = "history"
    }
    Note {
      visible: root.page === "advanced"
      text: root.t("diagnostics").arg(root.service.players.length)
    }
    Note {
      visible: root.page === "history" && !root.service.history.rows.length
      text: root.t("noHistory")
    }
    ListView {
      visible: root.page === "history"
      width: parent.width
      height: Style.space(220)
      clip: true
      activeFocusOnTab: true
      model: visible ? root.service.history.rows.slice().reverse() : []
      delegate: Label {
        required property var modelData
        width: ListView.view.width
        height: Style.space(30)
        color: root.theme.fg
        font.family: root.theme.family
        text: [modelData.artist, modelData.title].filter(Boolean).join(" — ")
      }
    }
  }
}
