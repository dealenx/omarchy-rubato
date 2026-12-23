import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Hyprland
import qs.Commons
import "media/SessionModel.js" as Model
import "policy/Arbitration.js" as Arbitration
import "policy/Interruptions.js" as Interruptions
import "settings/Settings.js" as Settings
import "audio"
import "policy/Handoff.js" as Handoff

Item {
  id: root
  readonly property string pluginId: "io.github.nsumbadze.rubato"
  property var shell: null
  property var widgets: []
  property var panelOwner: null
  readonly property bool locked: !widgets.length || widgets.some(w => !w || w.bar?.sessionLocked !== false)
  onLockedChanged: {
    if (locked) panelOwner = null
    resetAutomation()
  }
  function register(widget) {
    if (!widgets.includes(widget)) widgets = widgets.concat([widget])
  }
  function unregister(widget) {
    widgets = widgets.filter(w => w && w !== widget)
    if (panelOwner === widget) panelOwner = null
  }
  function togglePanel(settingsOnly) {
    const available = widgets.filter(w => w && (settingsOnly || w.visible))
    const name = Hyprland.focusedMonitor?.name
    const widget = available.find(w => w.window?.screen?.name === name) || available[0]
    if (!locked && widget) {
      if (settingsOnly) widget.openSettings()
      else widget.togglePanel()
    }
  }

  readonly property var entry: {
    // The host can publish barConfig to plugins one write late. The bar hands
    // its widgets the current entry, so prefer that. Editing a stale copy
    // would also drop the previous change.
    const live = widgets.find(w => w && Object.keys(w.settings || {}).length)
    if (live) return live.settings
    const layout = shell?.barConfig?.layout ?? {}
    for (const key of Object.keys(layout)) {
      if (!Array.isArray(layout[key])) continue
      const item = layout[key].find(e => e?.id === pluginId)
      if (item) return item
    }
    return {}
  }
  readonly property var prefs: Settings.validate(entry)
  function update(group, key, value) {
    if (!shell || prefs.future || !prefs[group]) return false
    const copy = Object.assign({}, entry, {schema: 1})
    copy[group] = Object.assign({}, entry[group])
    copy[group][key] = value
    if (group === "privacy" && key === "remoteArtwork" && entry.appearance?.remoteArtwork !== undefined) {
      copy.appearance = Object.assign({}, entry.appearance)
      delete copy.appearance.remoteArtwork
    }
    return shell.updateEntryInline(pluginId, copy)
  }
  function setArtwork(mode) {
    if (!shell || prefs.future || !["off", "local-safe", "spotify", "https"].includes(mode)) return false
    const appearance = Object.assign({}, entry.appearance, {artworkPolicy: mode === "https" ? "local-safe" : mode})
    delete appearance.remoteArtwork
    const privacy = Object.assign({}, entry.privacy, {remoteArtwork: mode === "https"})
    return shell.updateEntryInline(pluginId, Object.assign({}, entry, {schema: 1, appearance, privacy}))
  }
  function setHistory(policy) {
    if (!shell || prefs.future) return false
    const privacy = Object.assign({}, entry.privacy, {historyPolicy: policy, historyEnabled: policy === "record"})
    return shell.updateEntryInline(pluginId, Object.assign({}, entry, {schema: 1, privacy}))
  }
  function handoff() {
    if (!current || locked || prefs.interruption.mode === "disabled") return
    if (!current.playing) dispatch(current, "play")
    else evaluate({kind: "control", id: current.id}, {kind: "handoff", id: current.id})
  }
  function resumeVictim(row) {
    if (locked || !held.includes(row) || !row.canPlay || !row.player || !players.includes(row.player)
        || row.player.uniqueId !== row.track || row.player.playbackState !== MprisPlaybackState.Paused) return
    resetAutomation()
    row.player.play()
  }
  readonly property string automationPolicy: JSON.stringify([prefs.interruption, prefs.priority])
  onAutomationPolicyChanged: resetAutomation()

  property var players: Mpris.players ? Mpris.players.values : []
  property int sequence: 0
  property var instances: []
  function reconcile() {
    instances = players.map(p => instances.find(i => i.player === p) || {player: p, id: ++sequence})
  }
  onPlayersChanged: reconcile()
  Component.onCompleted: reconcile()

  readonly property var allSessions: Model.snapshot(instances.map(i => i.player),
    MprisPlaybackState.Playing, MprisPlaybackState.Paused).map(row => {
      const instance = instances[row.index]
      const p = instance.player
      const app = Model.application(p)
      return Object.assign(row, instance, {
        app, browser: Model.browser(p), priority: Number(prefs.priority.applications[app]) || 0,
        canPlay: !!(p.canControl && p.canPlay), canPause: !!(p.canControl && p.canPause)
      })
    })
  readonly property var sessions: allSessions.filter(r => !prefs.priority.excludedApplications.includes(r.app))
  property var selection: Arbitration.initial()
  property var ledger: Interruptions.initial()
  readonly property var current: sessions.find(r => r.id === selection.selected) ?? sessions[0] ?? null
  readonly property var held: sessions.filter(r => ledger.claims[r.id] && !ledger.claims[r.id].sent)
  readonly property alias artwork: covers
  readonly property alias history: historyStore
  ArtworkManager { id: covers; service: root }
  HistoryStore { id: historyStore; service: root }
  readonly property alias audio: audioRegistry
  AudioRegistry {
    id: audioRegistry
    sessions: root.sessions
    mixerOpen: !!root.panelOwner?.panel?.loadedContent?.mixing && !root.locked
    onRouteChanged: root.resetAutomation()
  }

  // Allow asynchronous initial discovery to settle without treating an existing
  // player as a new interruption. An idle, disabled policy has no timer.
  property bool armed: false
  Timer {
    id: settle
    interval: 2000
    onTriggered: {
      root.armed = true
      root.evaluate()
    }
  }
  Timer { id: deadline; onTriggered: root.evaluate() }
  onPrefsChanged: Qt.callLater(evaluate)
  onSessionsChanged: Qt.callLater(evaluate)
  property var transfer: null
  property string feedback: ""
  Timer { id: notice; interval: 1800; onTriggered: root.feedback = "" }
  function inform(key) { feedback = key; notice.restart() }
  Timer { id: timeout; interval: 2000; onTriggered: root.cancelTransfer("transferTimeout") }
  function cancelTransfer(reason) {
    if (!transfer) return
    timeout.stop()
    const partial = transfer.pausing
    ledger = Interruptions.isolatePair(ledger, transfer, Date.now())
    transfer = null
    inform(partial ? "transferPartial" : reason || "transferCanceled")
    Qt.callLater(evaluate)
  }
  function captureTransfer(target) {
    if (locked || transfer || !target?.player?.canControl || !current?.player?.canControl || !sessions.includes(target)) return null
    return Handoff.begin(current,target,Date.now(),audio.route,selection.pinned)
  }
  function canTransfer(target) { return !!captureTransfer(target) }
  function transferTo(target, captured = captureTransfer(target)) {
    if (!captured || !canTransfer(target) || captured.to !== target.id ||
        Handoff.check(captured,sessions,Date.now(),audio.route,current?.id,selection.pinned)==="cancel") return false
    ledger = Interruptions.isolatePair(ledger, captured, Date.now())
    selection = Object.assign({},selection,{selected:current.id})
    feedback = ""
    transfer = Handoff.begin(current,target,Date.now(),audio.route,selection.pinned)
    timeout.restart()
    if (!target.playing) target.player.play()
    Qt.callLater(evaluate)
    return true
  }
  function checkTransfer() {
    const job = transfer
    const now = Date.now()
    const result = Handoff.check(job,sessions,now,audio.route,current?.id,selection.pinned)
    const from = current?.player
    const to = sessions.find(r=>r.id===job.to)?.player
    if (result==="cancel" || locked || !from || !to || !players.includes(from) || !players.includes(to)
        || from.uniqueId!==job.oldTrack || to.uniqueId!==job.newTrack || !from.canControl || !to.canControl) {
      cancelTransfer(now >= job.deadline ? "transferTimeout" : "transferCanceled")
      return
    }
    if (result==="wait") return
    if (to.playbackState!==MprisPlaybackState.Playing) { cancelTransfer(); return }
    if (result==="pause") {
      if (!from.canPause || from.playbackState!==MprisPlaybackState.Playing) { cancelTransfer(); return }
      transfer = Object.assign({},job,{pausing:true,deadline:now+2000})
      timeout.restart()
      from.pause()
      Qt.callLater(evaluate)
      return
    }
    if (from.playbackState!==MprisPlaybackState.Paused) { cancelTransfer(); return }
    timeout.stop()
    transfer = null
    ledger = Object.assign({},ledger,{seen:Object.assign({},ledger.seen,{
      [job.to]:{playing:true,track:job.newTrack}
    })})
    selection = Arbitration.decide(selection,sessions,now,{kind:"select",id:job.to},
      prefs.playback.selectionProtectionSeconds*1000,prefs.playback.follow)
    Qt.callLater(evaluate)
  }
  function toggleSession(row) {
    if (locked || transfer || !sessions.includes(row) || !Model.allowed(row.player,"playPause")) return
    evaluate(null,{kind:"row",id:row.id})
    row.player.togglePlaying()
  }
  function adjustVolume(delta) {
    const row = current
    if (!row || locked) return
    const p = row.player
    if (!p?.canControl || !p.volumeSupported || !Number.isFinite(p.volume) || p.volume < 0) {
      inform("noVolume")
      return
    }
    const instance = instances.find(i => i.id === row.id)
    if (!instance) return
    if (!Number.isFinite(delta)) return
    if (delta === 0) {
      if (p.volume > 0) instance.lastVolume = p.volume
      p.volume = p.volume > 0 ? 0 : instance.lastVolume || 0.5
    } else if (delta < 0) p.volume = Math.max(0, p.volume + delta)
    else if (p.volume < 1) p.volume = Math.min(1, p.volume + delta)
  }
  function resetAutomation() {
    cancelTransfer()
    armed = false
    ledger = Interruptions.initial()
    Qt.callLater(evaluate)
  }
  function evaluate(intent, manual) {
    if (transfer) {
      if (intent || manual || locked) cancelTransfer()
      else { checkTransfer(); return }
    }
    const now = Date.now()
    const rows = sessions
    const enabled = !locked && prefs.interruption.mode !== "disabled" && !!audio.route
    if (!enabled) settle.stop()
    else if (!armed && !settle.running) settle.start()
    const next = Interruptions.advance(ledger, rows, now, prefs.interruption,
      enabled && armed ? audio.route : "", manual)
    ledger = next.state
    selection = Arbitration.decide(selection, rows, now, intent, prefs.playback.selectionProtectionSeconds * 1000, prefs.playback.follow)
    const due = Math.min(selection.due || Infinity, ledger.due || Infinity)
    deadline.stop()
    if (Number.isFinite(due)) {
      deadline.interval = Math.max(1, due - now)
      deadline.start()
    }
    for (const action of next.actions) {
      const victim = sessions.find(r => r.id === action.id)
      const p = victim?.player
      if (locked || !p || p.uniqueId !== action.track || !players.includes(p) || !p.canControl) {
        resetAutomation()
        break
      }
      if (action.kind === "pause" && p.canPause && p.playbackState === MprisPlaybackState.Playing) p.pause()
      else if (action.kind === "play" && p.canPlay && p.playbackState === MprisPlaybackState.Paused) p.play()
      else { resetAutomation(); break }
    }
  }
  function select(row, kind) {
    if (!row?.player || !sessions.includes(row) || locked) return false
    if (kind !== "pin" && kind !== "auto" && selection.pinned && row.id !== selection.pinned) return false
    evaluate({kind: kind || "select", id: row.id})
    return true
  }
  function cycle(step) {
    if (!current) return
    const index = sessions.indexOf(current)
    select(sessions[(index + step + sessions.length) % sessions.length])
  }
  function allowed(action) { return Model.allowed(current?.player, action) }
  function dispatch(row, action, seconds) {
    const p = row?.player
    if (locked || !p || row.id !== current?.id || p !== current.player || !players.includes(p)
        || p.uniqueId !== row.track) return false
    if (action === "pause" && ledger.claims[row.id])
      evaluate(null,{kind:"override",id:row.id})
    if (!Model.allowed(p, action) || (action === "seek" && !Number.isFinite(seconds))
        || (action === "playPause" && row.playing !== current.playing)) return false
    const starting = action === "play" || (action === "playPause" && !row.playing)
    evaluate({kind: "control", id: row.id}, {kind: starting ? "play" : "override", id: row.id})
    switch (action) {
      case "play": p.play(); break
      case "pause": p.pause(); break
      case "raise": p.raise(); break
      case "playPause": p.togglePlaying(); break
      case "previous": p.previous(); break
      case "next": p.next(); break
      case "shuffle": p.shuffle = !p.shuffle; break
      case "repeat":
        p.loopState = p.loopState === MprisLoopState.None ? MprisLoopState.Playlist
          : p.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
        break
      case "seek":
        p.position = Math.max(0, Math.min(seconds, p.length))
        break
      default: return false
    }
    return true
  }

  ShellIpc {
    target: "rubato"
    function artworkStatus(): string { return root.locked ? "locked" : root.artwork.status }
    function status(): string { return JSON.stringify(Model.summary(root.players.length, root.sessions)) }
    function settings(): void { root.togglePanel(true) }
    function toggle(): void { root.togglePanel() }
    function playPause(): void { root.dispatch(root.current, "playPause") }
    function play(): void { root.dispatch(root.current, "play") }
    function pause(): void { root.dispatch(root.current, "pause") }
    function previous(): void { root.dispatch(root.current, "previous") }
    function next(): void { root.dispatch(root.current, "next") }
    function sourceNext(): void { root.cycle(1) }
    function sourcePrevious(): void { root.cycle(-1) }
    function togglePin(): void { root.select(root.current, "pin") }
    function cancelInterruption(): void { root.resetAutomation() }
  }
}
