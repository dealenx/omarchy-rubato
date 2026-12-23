import "ui/Palette.js" as CoverColors
import QtQuick
import Quickshell
import qs.Commons as Commons

Item {
  id: root
  required property var service
  readonly property var prefs: service.prefs
  readonly property string policy: prefs.appearance.artworkPolicy === "local-safe" && prefs.privacy.remoteArtwork
    ? "https" : prefs.appearance.artworkPolicy
  readonly property bool paletteNeeded: prefs.appearance.colorMode === "dynamic" || prefs.appearance.artworkAccent
  readonly property bool thumbnailNeeded: service.widgets.some(w => w?.visible && (w.opened || w.coverItem?.visible))
  readonly property string candidate: {
    if (service.locked || policy === "off") return ""
    if (!thumbnailNeeded && !(paletteNeeded && service.widgets.some(w => w?.visible))) return ""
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
    return JSON.stringify([policy, url, spotifyCover ? null : [row?.id, row?.track, row?.browser]])
  }
  property string image: ""
  property bool decoded: false
  property string failure: ""
  readonly property bool failed: failure !== ""
  readonly property string status: policy === "off" ? "coverOff" : failed ? failure
    : !candidate ? "coverMissing" : !url ? (spotifyCover ? "allowSpotify" : "coverBlocked")
    : decoded && image ? "coverReady" : "coverLoading"

  // The helper only confirms that a thumbnail was written. Wait for an
  // actual Image consumer before declaring success, including on the bar.
  function reportDecode(ticket, path, ok) {
    if (ticket !== generation || !path || path !== image) return
    if (!ok) {
      failure = "coverDisplay"
      image = ""
      decoded = false
      return
    }
    decoded = true
  }

  function isThumbnail(result) {
    // Either filename can be returned while the shell reloads the plugin.
    return typeof result === "string" && /^file:\/\/\/.*\/omarchy-rubato\/(?:[a-f0-9]{64}-)?[a-f0-9]{64}\.png$/.test(result)
  }
  function acceptResult(result) {
    decoded = false
    if (isThumbnail(result)) {
      image = result
      failure = ""
      return
    }
    const known = ["coverBlocked", "coverDenied", "coverNotFound", "coverRateLimit",
      "coverServer", "coverFormat", "coverNetwork", "coverTls", "coverDecoder", "coverLocal", "storageError"]
    image = ""
    failure = known.includes(result?.error) ? result.error : "coverFailed"
  }
  property string cacheStatus: ""
  function clearCache() {
    if (policy !== "off" || worker.request) return
    cacheStatus = "clearingCovers"
    worker.start({operation: "clearCovers"})
  }
  readonly property bool busy: !!worker.request
  onPolicyChanged: cacheStatus = ""
  property int generation: 0
  onRequestKeyChanged: refresh(false)
  property bool rebuild: false
  function refresh(retry) {
    rebuild = retry === true && failure === "coverDisplay"
    generation++
    decoded = false
    image = ""
    failure = ""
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
      worker.start({operation: "cover", diagnostics: true, rebuild: root.rebuild, url: root.url,
        browser: !!root.service.current?.browser, remote: root.policy, generation: root.generation})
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
      root.acceptResult(result)
    }
  }
  // In a narrow bar there may be an accent consumer but no tile to
  // acknowledge decoding. Only validate the sanitized local thumbnail.
  Image {
    visible: false
    source: !root.thumbnailNeeded && root.paletteNeeded ? root.image : ""
    sourceSize: Qt.size(32,32)
    asynchronous: true
    onStatusChanged: {
      if (status !== Image.Ready && status !== Image.Error) return
      const ticket = root.generation, path = String(source), ok = status === Image.Ready
      Qt.callLater(() => root.reportDecode(ticket,path,ok))
    }
  }
  ColorQuantizer {
    id: quantizer
    source: root.paletteNeeded ? root.image : ""
    depth: 2
    rescaleSize: 64
  }
  readonly property color accent: accentFor(Commons.Color.popups.background, Commons.Color.accent)
  function accentFor(background, fallback) {
    if (image && (prefs.appearance.colorMode === "dynamic" || prefs.appearance.artworkAccent)) {
      const pick = CoverColors.accent(quantizer.colors, background)
      if (pick) return Qt.rgba(pick.r, pick.g, pick.b, 1)
    }
    return fallback
  }
}
