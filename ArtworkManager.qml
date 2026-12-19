import QtQuick
import Quickshell
import qs.Commons as Commons

Item {
  id: root
  required property var service
  readonly property var prefs: service.prefs
  readonly property string url: {
    if (service.locked || prefs.appearance.artworkPolicy === "off"
        || !service.widgets.some(w => w?.visible && (w.opened || w.full || w.mode === "artwork"))) return ""
    const value = String(service.current?.player?.trackArtUrl || "")
    if (value.length > 4096) return ""
    return value.startsWith("file:///") || (prefs.privacy.remoteArtwork && value.startsWith("https://")) ? value : ""
  }
  property string image: ""
  onUrlChanged: {
    image = ""
    if (worker.running) worker.running = false
    if (url) debounce.restart()
  }
  Timer {
    id: debounce
    interval: 350
    onTriggered: {
      if (!root.url) return
      if (worker.request) { restart(); return }
      worker.start({operation: "cover", url: root.url, remote: root.prefs.privacy.remoteArtwork})
    }
  }
  PrivateJob {
    id: worker
    onFinishedRequest: (input, result) => {
      if (input?.url === root.url && typeof result === "string" && /^file:\/\/\/.*\/[a-f0-9]{64}\.png$/.test(result))
        root.image = result
    }
  }
  ColorQuantizer {
    id: palette
    source: root.prefs.appearance.colorMode === "dynamic" || root.prefs.appearance.artworkAccent ? root.image : ""
    depth: 2
    rescaleSize: 64
  }
  function luminance(c) {
    const linear = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
    return linear(c.r) * 0.2126 + linear(c.g) * 0.7152 + linear(c.b) * 0.0722
  }
  readonly property color accent: {
    const bg = luminance(Commons.Color.popups.background) + 0.05
    if (image && (prefs.appearance.colorMode === "dynamic" || prefs.appearance.artworkAccent)) {
      for (const color of palette.colors) {
        const fg = luminance(color) + 0.05
        if (Math.max(bg / fg, fg / bg) >= 4.5) return color
      }
    }
    return Commons.Color.accent
  }
}
