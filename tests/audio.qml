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
    onTriggered: {
      const registry = root.audio
      const rows = registry.streams
      const a = rows.find(s => s.node.name === "RubatoTestA")
      const b = rows.find(s => s.node.name === "RubatoTestB")
      if (step === 0 && rows.length === 2 && a && b && a.label === b.label && a.serial && b.serial) {
        registry.change(Object.assign({}, b, {serial:a.serial}), 0.3, false)
        registry.change(a, 0.42, false)
      } else if (step === 1 && a && Math.abs(a.node.audio.volume - 0.42) < 0.001) {
        registry.change(a, 0, true)
      } else if (step === 2 && a?.node.audio.muted) {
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
