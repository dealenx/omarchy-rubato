import QtQuick
import Quickshell

ShellRoot {
  id: root
  property var audio
  Component.onCompleted: {
    if (!Quickshell.env("PIPEWIRE_REMOTE") || Quickshell.env("PIPEWIRE_REMOTE") !== Quickshell.env("XDG_RUNTIME_DIR") + "/pipewire-0") throw Error("Missing test graph")
    const c = Qt.createComponent(Quickshell.env("RUBATO_URL") + "audio/AudioRegistry.qml")
    if (c.status !== Component.Ready) throw Error(c.errorString())
    audio = c.createObject(null, {mixerOpen: true})
  }
  Timer {
    interval: 500
    running: true
    repeat: true
    property int step: 0
    property var oldStream
    onTriggered: {
      const registry = root.audio
      const rows = registry.streams
      const a = rows.find(s => s.node.name === "RubatoTestA")
      const b = rows.find(s => s.node.name === "RubatoTestB")
      const d = rows.find(s => s.node.name === "RubatoTestD")
      if (step === 0 && rows.length === 2 && a && b && a.duplicate && b.duplicate && a.number !== b.number && a.label === b.label && a.serial && b.serial) {
        registry.change(Object.assign({}, b, {serial:a.serial}), 0.3, false)
        registry.change(a, 0.42, false)
      } else if (step === 1 && a && Math.abs(a.node.audio.volume - 0.42) < 0.001) {
        registry.change(a, 0, true)
      } else if (step === 2 && a?.node.audio.muted) {
        a.node.audio.volume = 0
      } else if (step === 3 && a.node.audio.volume === 0) {
        registry.change(a,0,true)
      } else if (step === 4 && !a.node.audio.muted && a.node.audio.volume === 0) {
        registry.change(a,0.42,false)
        registry.change(a,0,true)
      } else if (step === 5 && a.node.audio.muted) {
        a.node.audio.volume = 0.7
      } else if (step === 6 && a.node.audio.muted) {
        registry.change(a,0,true)
      } else if (step === 7 && !a.node.audio.muted && Math.abs(a.node.audio.volume-0.7)<0.001) {
        a.node.audio.muted = true
      } else if (step === 8 && a.node.audio.muted) {
        registry.change(a,0.42,false)
      } else if (step === 9 && a.node.audio.muted && Math.abs(a.node.audio.volume-0.42)<0.001) {
        registry.change(a,0,true)
        registry.change(a,0,true)
      } else if (step === 10 && a.node.audio.muted) {
        console.log("ADD_SENTINEL")
      } else if (step === 11 && d) {
        oldStream = d
        console.log("REPLACE_SENTINEL")
      } else if (step === 12 && d && d.serial !== oldStream.serial) {
        registry.change(oldStream,0.1,false)
        registry.change(Object.assign({},d,{serial:oldStream.serial}),0,true)
      } else if (step === 13 && d && !d.node.audio.muted) {
        registry.mixerOpen = false
        registry.change(b, 0, true)
        if (!registry.streams.length) { Qt.quit(); return }
      } else {
        console.error("Error: mixer step", step, rows.length, a?.label, a?.serial, a?.node.audio.volume)
        Qt.exit(1)
      }
      step++
    }
  }
}
