import qs.Commons as Commons
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Hyprland
import qs.Commons
import qs.Ui as Ui

ShellRoot {
  id: root
  property var service: null
  property var first: null
  property var second: null

  function load(file, parent, props) {
    const component = Qt.createComponent(Quickshell.env("RUBATO_URL") + file)
    if (component.status !== Component.Ready) throw Error(component.errorString())
    const item = component.createObject(parent, props)
    if (!item) throw Error("could not load " + file)
    return item
  }

  function check(ok, message) {
    if (!ok) { console.error("Error: " + message); Qt.exit(1) }
  }

  QtObject {
    id: facade
    property var barConfig: ({layout: {left: [{id: "io.github.nsumbadze.rubato"}]}})
    function updateEntryInline(key, next) {
      if (key !== bar.pluginId) return false
      barConfig = {layout:{left:[Object.assign({id:key}, next)]}}
      return true
    }
    function serviceFor(key) {
      return key === "io.github.nsumbadze.rubato" ? root.service : null
    }
  }
  Ui.PluginBarApi {
    id: bar
    pluginId: "io.github.nsumbadze.rubato"
    moduleName: pluginId
    shell: facade
    barSize: 28
    barForeground: "white"
  }
  Item { id: host }
  property var surface: null
  property var otherSurface: null
  Timer {
    id: settled
    interval: 300
    onTriggered: {
      root.check(root.first.session.playing && root.second.session.source === "sampleB", "D-Bus update")
      console.log("RUBATO_PASS")
      Qt.quit()
    }
  }
  Timer {
    id: finish
    interval: 1400
    onTriggered: {
      root.check(root.first.opened && root.first.panel.loadedContent, "mapped popup")
      const page = Quickshell.env("RUBATO_PAGE")
      if (["art", "wide", "rounded"].includes(page)) {
        const header = root.first.panel.loadedContent.header
        root.check(header.coverItem.ready, "thumbnail decoded")
        root.check(header.landscape === (page === "wide"), "thumbnail shape")
        if (page === "wide") root.check(Math.abs(header.coverItem.width / header.coverItem.height - 16/9) < 0.03, "landscape ratio")
        if (page === "rounded") root.check(header.coverItem.rounded, "rounded GPU cover")
        const art = root.service.artwork
        root.check(art.image.startsWith("file://" + Quickshell.env("XDG_CACHE_HOME") + "/omarchy-rubato/"), "sanitized thumbnail")
        root.check(art.accent.r > 0.9 && art.accent.g > 0.6 && art.accent.b < 0.4, "dynamic accent")
        root.service.update("appearance","artworkPolicy","off")
        root.check(!art.image && !art.url, "clear artwork")
        art.clearCache()
      }
      root.first.panel.loadedContent.configuring = false
      root.first.panel.loadedContent.mixing = false
      root.check(root.first.panel.loadedContent.seek.sampling, "visible progress")
      stress.start()
    }
  }
  Timer {
    id: stress
    interval: 32
    repeat: true
    property int cycles: 0
    onTriggered: {
      for (let i = 0; i < 5; ++i) {
        root.first.close()
        root.first.open()
      }
      cycles += 5
      if (cycles < 500) return
      stop()
      if (root.otherSurface) {
        root.check(root.second.budget !== root.first.budget, "per-screen budget")
        root.second.open()
        root.check(!root.first.opened && root.second.opened, "popup handoff")
        root.second.close()
      }
      root.check(!root.service.history.failed && root.service.history.rows.length === 1, "private history write")
      if (Quickshell.env("RUBATO_PAGE") === "art")
        root.check(root.service.artwork.cacheStatus === "coversCleared", "private cover deletion")
      root.check(root.service.widgets.length === 2, "widget registration count")
      root.first.close()
      root.check(!root.first.panel.loadedContent.seek.sampling, "stopped progress")
      console.log("RUBATO_PASS")
      Qt.quit()
    }
  }

  Component.onCompleted: {
    // In a running Omarchy shell these are already used by stock services and the bar.
    if (Quickshell.env("RUBATO_BENCH")) {
      console.log("HOST", Mpris.players.values.length, Pipewire.nodes.values.length,
        Style.font.body, Commons.Color.popups.text, Commons.I18n.language, Hyprland.monitors.values.length)
      if (Quickshell.env("RUBATO_BENCH") === "baseline") return
    }
    first = load("BarWidget.qml", host, {bar})
    check(!first.visible && !first.implicitWidth, "missing service")
    service = load("Service.qml", null, {})
    service.shell = facade
    second = load("BarWidget.qml", host, {bar})
    check(first.mediaService === service && second.mediaService === service, "shared service")
  }

  Timer {
    running: !Quickshell.env("RUBATO_BENCH")
    interval: 800
    onTriggered: {
      const ipc = IpcRegistry.call("rubato", "status", [])
      root.check(ipc.ran, "missing IPC handler")
      console.log("RUBATO_COUNTS", ipc.output)
      if (Quickshell.env("RUBATO_LIVE") !== "1") {
        if (Quickshell.env("RUBATO_BUS_TEST") === "history") {
          root.service.players = [fixture]
          root.check(root.service.setHistory("record"), "record consent")
          historyTest.start()
          return
        }
        if (Quickshell.env("RUBATO_BUS_TEST") === "focus") {
          root.check(root.service.audio.sink?.name === "TestHeadphones" && root.service.audio.route, "private output")
          root.service.update("interruption", "mode", "resume")
          focusTest.start()
          return
        }
        if (Quickshell.env("RUBATO_BUS_TEST") === "1") {
          const s = root.service
          if (s.sessions.length !== 2 || s.current.source !== "sampleA" || s.sessions[1].source !== "sampleB") {
            Qt.exit(1)
            return
          }
          root.check(s.select(s.sessions[1]), "source select")
          root.check(s.select(s.current, "pin"), "pin")
          root.check(!s.select(s.sessions[0]), "pin retained")
          root.check(IpcRegistry.call("rubato", "playPause", []).ran, "IPC toggle")
          root.check(s.dispatch(s.current, "seek", 30), "D-Bus seek")
          settled.start()
          return
        }
        root.check(!root.first.visible && !root.second.visible, "expected empty private bus")
        if (Quickshell.env("RUBATO_PANEL") === "1") {
          const page = Quickshell.env("RUBATO_PAGE")
          root.surface = root.load("tests/window.qml", null, {screen:Quickshell.screens[0]})
          if (page === "dual") {
            root.check(Quickshell.screens.length === 2, "two screens")
            root.otherSurface = root.load("tests/window.qml", null, {screen:Quickshell.screens[1]})
            root.second.parent = root.otherSurface.contentItem
          }
          root.first.parent = root.surface.contentItem
          root.first.x = page === "preview" ? 226 : 250
          root.first.y = 2
          fixture.identity = "Harmonic"
          fixture.trackTitle = "Northern Lines"
          fixture.trackArtist = "Glass Harbour"
          root.service.players = [fixture]
          root.first.open()
          const view = root.first.panel.loadedContent
          root.service.update("privacy", "historyScope", "local")
          root.service.setHistory("record")
          Qt.callLater(function() {
            root.service.history.enqueue("append", {add:{app:"fixture", at: Math.floor(Date.now()/1000), title:"Track", artist:"Artist"}})
          })
          if (["art", "wide", "rounded"].includes(page)) {
            root.service.update("appearance", "colorMode", "dynamic")
            fixture.trackArtUrl = "file://" + Quickshell.env("HOME") + "/Music/album.png"
          } else if (page === "mixer") view.mixing = true
          else if (page === "minimal" || page === "native") root.service.update("appearance", "preset", page)
          else if (page && page !== "preview" && page !== "dual") {
            view.configuring = true
            view.settingsPage.page = page === "settings" ? "" : page
          }
          finish.start()
          return
        }
        try { root.exercise() } catch (e) { console.error(e); Qt.exit(1); return }
      }
      console.log("RUBATO_PASS")
      Qt.quit()
    }
  }

  Connections {
    target: root.service?.history ?? null
    function onRowsChanged() {
      if (historyTest.deleting) root.check(!target.rows.length, "stale worker restored deleted history")
    }
  }
  Timer {
    id: historyTest
    interval: 500
    repeat: true
    property int step: 0
    property bool deleting: false
    onTriggered: {
      const s = root.service
      const h = s.history
      switch (step++) {
        case 0:
          root.check(h.recording && !h.local && !h.rows.length, "session-only consent")
          fixture.identity = "Firefox"
          break
        case 1:
          root.check(!h.eligible.length && !Object.keys(h.observed).length, "browser excluded")
          fixture.identity = "Fixture"
          break
        case 2:
          root.check(h.eligible.length === 1 && !h.rows.length, "delayed recording")
          fixture.trackTitle = "Revised"
          interval = 31000
          break
        case 3:
          root.check(h.rows.length === 1 && h.rows[0].title === "Revised", "record after sustained playback")
          interval = 500
          s.update("privacy", "remoteArtwork", true)
          break
        case 4:
          root.check(h.rows.length === 1, "artwork permission preserves session history")
          s.update("privacy", "historyScope", "local")
          break
        case 5:
          root.check(h.local && !h.rows.length, "no transfer of previous session history")
          h.enqueue("append", {add:{app:"fixture", title:"Temporary", artist:"Artist", at:Math.floor(Date.now()/1000)}})
          deleting = true
          h.clear("")
          interval = 1200
          break
        case 6:
          root.check(!h.rows.length && !h.failed && !h.queue.length, "clear during write")
          s.setHistory("never")
          root.check(!h.recording, "opt out")
          console.log("RUBATO_PASS history lifecycle")
          Qt.quit()
      }
    }
  }

  Timer {
    id: focusTest
    interval: 2400
    repeat: true
    property int step: 0
    onTriggered: {
      const s = root.service
      const a = s.sessions.find(row => row.source === "sampleA")
      const b = s.sessions.find(row => row.source === "sampleB")
      switch (step++) {
        case 0:
        case 2:
          root.check(s.armed && a.playing && !b.playing && !s.held.length, "ready for interruption")
          root.check(s.select(b) && s.dispatch(b, "play"), "start competitor")
          break
        case 1:
          root.check(!a.playing && s.held[0] === a && b.playing, "pause acknowledgement")
          root.check(s.dispatch(b, "pause"), "end competitor")
          break
        case 3:
          root.check(!a.playing && b.playing && !s.held.length && s.audio.sink?.name === "TestSpeakers", "route cancellation")
          root.check(s.dispatch(b, "pause"), "end after route change")
          break
        case 4:
          root.check(!a.playing && !b.playing && !s.held.length, "no speaker resume")
          console.log("RUBATO_PASS guarded resume")
          Qt.quit()
      }
    }
  }

  Fixture { id: fixture }

  function exercise() {
    service.players = [fixture]
    check(first.visible && second.visible && first.session.playing, "playing")
    const label = first.labelItem
    check(label.textFormat === Text.PlainText && label.text.includes("<img"), "plain text")
    const panel = load("ui/MediaPanel.qml", host, { service, strings: {t: k => ["held", "diagnostics"].includes(k) ? "%1" : k}, showing: true, width: 340 })
    check(panel.seek.sampling, "progress enabled")
    check(service.update("bar", "maxWidth", 180), "save width")
    check(first.budget === Style.space(180) && second.budget === first.budget, "preferences shared")
    check(service.update("appearance", "preset", "minimal") && service.prefs.bar.maxWidth === 180, "merge")
    check(!service.prefs.privacy.historyEnabled && !service.prefs.privacy.remoteArtwork, "safe defaults")
    bar.sessionLocked = true
    check(service.locked && !service.dispatch(service.current, "next"), "locked command")
    bar.sessionLocked = false
    service.unregister(first)
    service.unregister(second)
    check(service.locked && !service.dispatch(service.current, "playPause"), "no widgets")
    service.register(first)
    service.register(second)
    const removed = service.current
    service.players = []
    service.players = [fixture]
    check(removed.id !== service.current.id && !service.dispatch(removed, "next"), "stale instance")
    const oldRow = service.current
    service.dispatch(oldRow, "next")
    check(!service.dispatch(oldRow, "seek", 12) && fixture.position === 86, "stale seek")
    check(service.dispatch(service.current, "seek", 500) && fixture.position === 243, "clamp")
    service.dispatch(service.current, "shuffle")
    service.dispatch(service.current, "repeat")
    check(fixture.shuffle && fixture.loopState === 2, "shuffle and repeat")
    fixture.canSeek = false
    check(!service.dispatch(service.current, "seek", 22), "capability")
    panel.header.coverClicked()
    check(panel.settingsPage?.page === "appearance", "cover opens appearance")
    for (const page of ["appearance", "bar", "playback", "priority", "interruption", "audio", "privacy", "advanced"]) panel.settingsPage.page = page
    const settings = panel.settingsPage
    settings.page = "appearance"
    for (const preset of ["native", "fusion", "minimal"]) {
      settings.change("preset", preset)
      check(panel.visuals.preset === preset && first.preset === preset && second.preset === preset, "live style handoff")
    }
    fixture.trackArtUrl = "https://example.invalid/art.png"
    check(!service.artwork.url && settings.read("artworkPolicy") === "local-safe", "remote artwork starts off")
    settings.change("artworkPolicy", "https")
    check(settings.confirmation === "networkWarning" && !service.artwork.url, "remote confirmation required")
    settings.back()
    check(!service.prefs.privacy.remoteArtwork, "cancel permission")
    settings.change("artworkPolicy", "https")
    settings.confirm()
    check(settings.read("artworkPolicy") === "https" && service.artwork.url === fixture.trackArtUrl, "remote permission")
    service.update("appearance", "remoteArtwork", false)
    check(!service.artwork.url && !service.prefs.privacy.remoteArtwork, "legacy revocation")
    settings.change("artworkPolicy", "https")
    settings.confirm()
    check(service.prefs.privacy.remoteArtwork && service.entry.appearance.remoteArtwork === undefined, "reconfirm")
    settings.change("artworkPolicy", "off")
    settings.change("artworkPolicy", "spotify")
    check(settings.confirmation === "spotifyWarning" && !service.artwork.url, "Spotify consent")
    settings.confirm()
    check(!service.artwork.url && !service.prefs.privacy.remoteArtwork, "Spotify rejects arbitrary hosts")
    fixture.trackArtUrl = "https://i.scdn.co/image/" + "a".repeat(40)
    check(service.artwork.url === fixture.trackArtUrl, "allow Spotify cover")
    const albumGeneration = service.artwork.generation
    fixture.next()
    check(service.artwork.generation === albumGeneration, "keep Spotify art across tracks")
    settings.change("artworkPolicy", "local-safe")
    check(!service.artwork.url && !service.prefs.privacy.remoteArtwork, "revoke permission")
    fixture.trackArtUrl = "file:///Music/current-cover.jpg"
    const fileGeneration = service.artwork.generation
    fixture.trackArtist = "Corrected artist"
    check(fileGeneration === service.artwork.generation, "ignore metadata edits")
    fixture.next()
    check(fileGeneration < service.artwork.generation, "refresh reused local file")
    fixture.trackArtUrl = ""
    panel.configuring = false
    panel.mixing = true
    panel.showing = false
    check(!panel.seek.sampling, "closed progress")
    panel.destroy()
    fixture.trackTitle = "x".repeat(2000)
    check(first.session.title.length === 512 && first.implicitWidth <= Style.space(260), "bounded")
    service.dispatch(service.current, "playPause")
    check(!second.session.playing && first.visible, "pause")
    bar.vertical = true
    check(first.implicitWidth === 28 && !label.text.includes("Artist"), "vertical icon")
    service.players = []
    check(!first.visible && !second.implicitHeight, "removal")
    const old = service
    service = null
    old.destroy()
    check(!first.mediaService && !second.mediaService, "detachment")
  }
}
