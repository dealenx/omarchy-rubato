import QtQuick
import Quickshell.Io

Process {
  id: job
  property var request: null
  signal finishedRequest(var input, var result)
  command: ["/usr/bin/python3", "-I", decodeURIComponent(String(Qt.resolvedUrl("tools/private_io.py")).replace(/^file:\/\//, ""))]
  stdout: StdioCollector { id: output }
  function start(input) {
    request = input
    stdinEnabled = true
    running = true
  }
  onStarted: {
    write(JSON.stringify(request))
    stdinEnabled = false
  }
  function finish(result) {
    const input = request
    if (!input) return
    request = null
    finishedRequest(input, result)
  }
  // A process that cannot start never emits exited.
  onRunningChanged: if (!running && request) {
    const input = request
    Qt.callLater(() => { if (!job.running && job.request === input) job.finish(null) })
  }
  onExited: code => {
    let result = null
    if (code === 0) {
      try { result = JSON.parse(output.text) } catch (_) {}
    }
    finish(result)
  }
}
