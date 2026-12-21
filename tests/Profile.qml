import QtQuick
import Quickshell

Timer {
  id: probe
  required property var harness
  required property var player
  readonly property var first: harness.first
  readonly property var second: harness.second
  readonly property var service: harness.service
  property int phase: 0
  property int count: 0
  property bool opening: false
  property string album: "file://" + Quickshell.env("HOME") + "/Music/"
  function begin(name, ms) {
    console.log("PROFILE",name)
    interval = ms
    phase++
    count = 0
  }
  interval: 1500
  repeat: true
  onTriggered: {
    switch (phase) {
    case 0:
      harness.surface = harness.load("tests/window.qml", null, {screen:Quickshell.screens[0]})
      harness.otherSurface = harness.load("tests/window.qml", null, {screen:Quickshell.screens[1]})
      first.parent = harness.surface.contentItem
      second.parent = harness.otherSurface.contentItem
      begin("warmup",2000)
      break
    case 1: begin("empty",60500); break
    case 2:
      service.players = [player]
      begin("playing",10000)
      break
    case 3:
      player.trackArtUrl = album+"album.png"
      service.update("appearance","colorMode","dynamic")
      begin("art",10000)
      break
    case 4:
      harness.check(service.artwork.decoded,"profile artwork")
      first.open()
      begin("open",10000)
      break
    case 5:
      second.open()
      begin("other",2000)
      break
    case 6:
      second.close()
      begin("bothClosed",8000)
      break
    case 7:
      console.log("Hidden cover bindings",!!first.panel.loadedContent?.header.coverItem.source,!!second.panel.loadedContent?.header.coverItem.source)
      first.open()
      begin("changes",1200)
      break
    case 8:
      harness.check(!second.panel.loadedContent?.header.coverItem.source,"hidden artwork source")
      harness.check(service.artwork.decoded,"changed cover")
      if (++count <= 10) {
        player.uniqueId++
        player.trackArtUrl = album+(count%2?"other.png":"album.png")
        break
      }
      first.close()
      begin("settle",700)
      break
    case 9:
      begin("cycles1-25",400)
      break
    case 10:
      if (opening) {
        harness.check(first.panel.visible && first.opened && (first.panel.reveal ?? 1) === 1,"open transition incomplete")
        first.close()
        opening=false
      } else {
        harness.check(!first.panel.visible && !first.opened,"close transition incomplete")
        if (count && count%25===0) console.log("PROFILE",count===100?"rapid":"cycles"+(count+1)+"-"+(count+25))
        if (count===100) { phase++; interval=60; count=0; break }
        first.open()
        opening=true
        count++
      }
      break
    case 11:
      first.togglePanel()
      if (++count===60) {
        first.close()
        begin("sustained",30000)
      }
      break
    case 12:
      service.players=[]
      begin("recovery",15000)
      break
    case 13: begin("done",500); break
    default: stop(); console.log("RUBATO_PASS"); Qt.quit()
    }
  }
}
