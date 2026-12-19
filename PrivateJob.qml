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
  onExited: code => {
    let result = null
    if (code === 0) {
      try { result = JSON.parse(output.text) } catch (_) {}
    }
    const input = request
    request = null
    finishedRequest(input, result)
  }
}
