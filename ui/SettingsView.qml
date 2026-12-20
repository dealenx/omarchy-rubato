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
    else if (page) page = ""
    else done()
  }
  function write(group, key, value) {
    failed = !service.update(group, key, value)
  }
  function overrideLayout(key, value) {
    const copy = Object.assign({}, overrides)
    if (key === "screen" && screenLayout) delete copy[screenName]
    else {
      const base = screenLayout || prefs.bar
      const next = {mode: base.mode, maxWidth: base.maxWidth}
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
      const copy = Object.assign({}, prefs.priority.applications)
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
        ["showPaused", toggle], ["wheelAction", ["track","none"]], ["primaryAction", ["playPause","panel"]]]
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
    maximumLineCount: 6
    wrapMode: Text.Wrap
    opacity: 0.85
  }
  component Button: Ui.Button {
    width: parent.width
    focusable: true
    leftAlign: true
    foreground: Commons.Color.popups.text
    enabled: !root.prefs.future
  }
  component Choices: Column {
    id: group
    required property string key
    required property var values
    width: parent.width
    spacing: Style.space(4)
    Label { width: parent.width; text: root.t(group.key); font.bold: true }
    RowLayout {
      width: parent.width
      spacing: Style.space(3)
      Repeater {
        model: group.values
        Ui.Button {
          required property string modelData
          Layout.fillWidth: true
          Layout.preferredWidth: 1
          Layout.minimumWidth: 0
          horizontalPadding: Style.space(2)
          focusable: true
          enabled: !root.prefs.future
          text: root.t(modelData)
          selected: root.read(group.key) === modelData
          foreground: Commons.Color.popups.text
          Accessible.name: root.t(group.key) + " " + text
          Accessible.checked: selected
          onClicked: if (!selected) root.change(group.key, modelData)
        }
      }
    }
  }
  Button {
    iconText: "󰁍"
    text: root.t(root.page || "settings")
    enabled: true
    onClicked: root.back()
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
      model: root.page ? [] : ["appearance","bar","playback","priority","interruption","audio","privacy","advanced"]
      Button {
        required property string modelData
        text: root.t(modelData)
        onClicked: root.page = modelData
      }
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
      TrackHeader {
        width: parent.width
        visible: !!root.service.current && root.page === "appearance"
        preview: true
        tokens: Tokens {
          preset: root.prefs.appearance.preset
          accent: root.service.artwork.accent
        }
        row: root.service.current
        image: visible ? root.service.artwork.image : ""
        unknown: root.t("unknown")
      }
      Choices { key: "artworkPolicy"; values: ["off", "local-safe", "spotify", "https"] }
      Note {
        readonly property var art: root.service.artwork
        text: root.t(art.policy === "off" ? "coverOff" : art.failed ? "coverFailed"
          : !art.candidate ? "coverMissing" : !art.url ? (art.spotifyCover ? "allowSpotify" : "coverBlocked")
          : art.image ? "coverReady" : "coverLoading")
      }
      Button {
        text: root.t("retry")
        visible: root.service.artwork.failed
        onClicked: root.service.artwork.refresh()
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
      Button {
        required property var modelData
        readonly property string key: modelData[0]
        readonly property var current: root.read(key)
        text: root.t(key) + "  ·  " + root.display(current)
        onClicked: {
          const values = modelData[1]
          root.change(key, values[(values.indexOf(current) + 1) % values.length])
        }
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
      onClicked: root.service.select(root.service.current, "auto")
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
        text: [modelData.artist, modelData.title].filter(Boolean).join(" — ")
      }
    }
  }
}
