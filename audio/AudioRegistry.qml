import "../policy/StreamMatching.js" as Matching
import QtQuick
import Quickshell.Services.Pipewire
import qs.Commons
import "../media/SessionModel.js" as Model

Item {
  id: root
  property bool mixerOpen: false
  property var sessions: []
  function association(stream) { return Matching.association(stream, streams, sessions) }
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property string output: Model.clean(sink?.description || sink?.nickname || sink?.name)
  property int routeGeneration: 0
  onSinkChanged: routeGeneration++
  Connections {
    target: root.sink
    function onPropertiesChanged() { root.routeGeneration++ }
    function onReadyChanged() { root.routeGeneration++ }
  }
  readonly property string route: sink?.ready ? String(sink.id) + "/" + routeGeneration : ""

  readonly property var candidates: {
    if (!mixerOpen) return []
    const nodes = Pipewire.nodes?.values ?? []
    const names = nodes.map(n => n?.name || "")
    return nodes.filter(n => n?.isStream && n.isSink && n.audio
      && !AudioNodes.isShellLevelMeter(n.name) && !AudioNodes.platformHides(n.name, names)
      && !String(n.name).startsWith("omarchy_speaker_tuning"))
  }
  PwObjectTracker { objects: root.sink ? [root.sink] : [] }
  PwObjectTracker { objects: root.candidates }
  property var numberedStreams: []
  readonly property var streams: numberedStreams
  onRowsChanged: numberedStreams = Matching.numbered(rows, numberedStreams)
  readonly property var rows: candidates.filter(n => n?.ready).map(n => {
    const props = n.properties
    return {
      node: n, serial: props["object.serial"], id: n.id,
      appId: Model.clean(props["application.id"]),
      label: Model.clean(props["application.name"] || n.description || n.name)
    }
  }).sort((a,b) => a.label.localeCompare(b.label) || a.id - b.id)

  function change(stream, value, mute) {
    const n = stream?.node
    if (!mixerOpen || !n?.ready || !n.audio || !streams.some(s => Matching.sameStream(s, stream))) return
    if (mute) n.audio.muted = !n.audio.muted
    else if (Number.isFinite(value)) n.audio.volume = Math.max(0, Math.min(1, value))
  }
}
