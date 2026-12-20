import QtQuick
import Quickshell
import qs.Commons as Commons

Item {
  id: root
  required property var service
  readonly property var prefs: service.prefs
  readonly property string policy: prefs.appearance.artworkPolicy === "local-safe" && prefs.privacy.remoteArtwork
    ? "https" : prefs.appearance.artworkPolicy
  readonly property string candidate: {
    if (service.locked || policy === "off" || !service.widgets.some(w =>
        w?.visible && (w.opened || w.full || w.mode === "artwork"))) return ""
    const value = String(service.current?.player?.trackArtUrl || "")
    return value.length <= 4096 ? value : ""
  }
  readonly property bool spotifyCover: /^https:\/\/i\.scdn\.co\/image\/[0-9a-fA-F]{40}$/.test(candidate)
  readonly property string url: {
    if (candidate.startsWith("file:///")) return candidate
    if (policy === "spotify" && spotifyCover) return candidate
    return policy === "https" && candidate.startsWith("https://") ? candidate : ""
  }
  // Local players can overwrite one file between tracks. Spotify image IDs
  // identify the same artwork across tracks and do not need a refresh.
  readonly property string requestKey: {
    if (!url) return ""
    const row = service.current
    return JSON.stringify([policy, url, spotifyCover ? null : [row?.id, row?.track]])
  }
  property string image: ""
  property bool failed: false
  property string cacheStatus: ""
  function clearCache() {
    if (policy !== "off" || worker.request) return
    cacheStatus = "clearingCovers"
    worker.start({operation: "clearCovers"})
  }
  readonly property bool busy: !!worker.request
  onPolicyChanged: cacheStatus = ""
  property int generation: 0
  onRequestKeyChanged: refresh()
  function refresh() {
    generation++
    image = ""
    failed = false
    debounce.stop()
    if (worker.running && worker.request?.operation === "cover") worker.running = false
    if (url) debounce.restart()
  }
  Timer {
    id: debounce
    interval: 350
    onTriggered: {
      if (!root.url) return
      if (worker.request) { restart(); return }
      worker.start({operation: "cover", url: root.url, remote: root.policy, generation: root.generation})
    }
  }
  PrivateJob {
    id: worker
    onFinishedRequest: (input, result) => {
      if (input?.operation === "clearCovers") {
        root.cacheStatus = result === true ? "coversCleared" : "storageError"
        return
      }
      if (input?.generation !== root.generation || input.url !== root.url) return
      if (typeof result === "string" && /^file:\/\/\/.*\/[a-f0-9]{64}-[a-f0-9]{64}\.png$/.test(result))
        root.image = result
      else root.failed = true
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
      // Keep the dominant hue, moving toward a contrasting endpoint when
      // the artwork itself would be hard to read against the current theme.
      for (const color of palette.colors) {
        if (color.a < 0.8) continue
        const end = bg > 0.229 ? 0 : 1
        for (let step = 0; step <= 10; ++step) {
          const t = step / 10
          const mix = v => v * (1 - t) + end * t
          const adjusted = Qt.rgba(mix(color.r), mix(color.g), mix(color.b), 1)
          const fg = luminance(adjusted) + 0.05
          if (Math.max(bg / fg, fg / bg) >= 4.5) return adjusted
        }
      }
    }
    return Commons.Color.accent
  }
}
