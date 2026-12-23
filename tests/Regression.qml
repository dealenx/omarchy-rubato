import QtQuick
import QtTest as Test

// Only run via smoke.sh with the private graph and fictional players.
Timer {
  id: test
  required property var harness
  required property var player
  required property var target
  readonly property var service: harness.service
  readonly property var widget: harness.first
  readonly property var panel: widget?.panel?.loadedContent
  property Component factory: Component { Test.TestEvent {} }
  property Component editor: Component { TextInput { width: 80; height: 20 } }
  property var input
  property Fixture other: Fixture { dbusName: "org.mpris.MediaPlayer2.other"; playbackState: 2 }
  property int step: 0
  property int errors: 0
  property int original
  property var focused
  function preference(node,key) {
    if (node.key===key && node.title && node.visible) return node
    for (const child of node.children) {
      const result=preference(child,key)
      if (result) return result
    }
    return null
  }
  property int pauses
  property var captured
  function expect(ok,name) {
    if (!ok) { errors++; console.log("REGRESSION",name) }
  }
  function row(p) { return service.sessions.find(r=>r.player===p) }
  function seek(drawer) {
    const x=drawer==="mixer"?140:drawer==="paused"?70:210
    const timeline=panel.seek
    player.position=8
    input.mouseClick(timeline,x,10,Qt.LeftButton,0,1)
    expect(Math.abs(player.position-x*player.length/timeline.width)<1,drawer+" seek")
    expect(timeline.sampling===row(player).playing,drawer+" sampling")
  }
  interval: 150
  repeat: true
  onTriggered: {
    switch(step++) {
    case 0:
      input=factory.createObject(panel)
      original=player.uniqueId
      input.mouseWheel(widget,40,10,0,0,0,1,1)
      expect(player.uniqueId===original,"tiny wheel")
      service.update("audio","showMixer",false)
      panel.forceActiveFocus()
      input.keyClick(Qt.Key_M,Qt.ShiftModifier,1)
      expect(!panel.mixing && player.volume===0.65,"disabled Shift+M")
      player.volume=0.65
      input.keyClick(Qt.Key_M,Qt.ControlModifier,1)
      expect(player.volume===0.65,"modified M")
      for (const v of [0,0.42,0.99,1,1.35,1.5]) {
        player.volume=v
        service.adjustVolume(0.05)
        expect(Math.abs(player.volume-Math.max(v,Math.min(1,v+0.05)))<0.001,"increase "+v)
        player.volume=v
        service.adjustVolume(-0.05)
        expect(Math.abs(player.volume-Math.max(0,v-0.05))<0.001,"decrease "+v)
      }
      service.update("audio","showMixer",true)
      input.keyClick(Qt.Key_M,Qt.ShiftModifier,1)
      break
    case 1:
      expect(panel.mixing,"enabled Shift+M")
      seek("mixer")
      panel.configuring=true
      break
    case 2:
      expect(!panel.seek.visible && !panel.seek.sampling,"settings replace the player")
      panel.settingsPage.page="privacy"
      panel.settingsPage.change("historyScope","local")
      widget.close()
      widget.open()
      expect(!panel.settingsPage?.confirmation,"dismissed consent")
      panel.configuring=false
      service.players=[player,target,other]
      panel.choosing=true
      break
    case 3:
      seek("players")
      panel.choosing=false
      player.playbackState=2
      seek("paused")
      player.canSeek=false
      player.position=8
      input.mouseClick(panel.seek,140,10,Qt.LeftButton,0,1)
      expect(player.position===8,"unsupported seek")
      player.canSeek=true
      player.playbackState=1
      widget.close()
      service.update("bar","maxWidth",96)
      service.setArtwork("spotify")
      player.trackArtUrl="https://i.scdn.co/image/"+"a".repeat(40)
      expect(!service.artwork.url,"hidden thumbnail")
      service.update("appearance","colorMode","dynamic")
      expect(!!service.artwork.url,"dynamic accent demand")
      service.setArtwork("off")
      widget.open()
      service.update("interruption","mode","resume")
      interval=2300
      break
    case 4:
      target.playbackState=1
      service.select(row(target))
      service.handoff()
      interval=1800
      break
    case 5:
      expect(service.held.some(r=>r.player===player),"initial claim")
      service.toggleSession(row(other))
      interval=800
      break
    case 6:
      expect(service.held.some(r=>r.player===player) && target.playbackState===1,"independent claim")
      other.playbackState=2
      target.playbackState=2
      interval=1900
      break
    case 7:
      expect(player.playbackState===1,"owned resume")
      service.update("interruption","mode","disabled")
      player.playbackState=1
      service.select(row(player))
      captured=service.captureTransfer?.(row(target))
      service.select(row(other))
      expect(!!captured && !service.transferTo(row(target),captured),"stale source")
      service.select(row(player))
      target.refuse=player.refuse=true
      pauses=player.pauseCalls
      expect(service.transferTo(row(target)),"begin transfer")
      interval=150
      break
    case 8:
      expect(player.pauseCalls===pauses,"await play")
      target.playbackState=1
      break
    case 9:
      expect(service.transfer && player.pauseCalls===pauses+1 && service.current.player===player,"await pause")
      player.playbackState=2
      break
    case 10:
      expect(!service.transfer && service.current.player===target && player.pauseCalls===pauses+1,"confirmed transfer")
      target.playbackState=2
      player.playbackState=1
      service.select(row(player))
      service.transferTo(row(target))
      target.playbackState=1
      interval=2300
      break
    case 11:
      expect(!service.transfer && service.feedback==="transferPartial" && player.pauseCalls===pauses+2,"pause refusal")
      target.playbackState=2
      service.transferTo(row(target))
      break
    case 12:
      expect(!service.transfer && service.feedback==="transferTimeout","play timeout")
      target.playbackState=1
      interval=200
      break
    case 13:
      expect(player.pauseCalls===pauses+2,"late play")
      target.playbackState=2
      service.transferTo(row(target))
      service.players=[player,other]
      break
    case 14:
      expect(!service.transfer && player.pauseCalls===pauses+2,"lost destination")
      service.players=[player,target,other]
      service.select(row(player))
      service.transferTo(row(target))
      service.select(row(other))
      target.playbackState=1
      break
    case 15:
      expect(!service.transfer && player.pauseCalls===pauses+2 && !other.pauseCalls,"third player selected")
      service.select(row(player))
      panel.configuring=true
      panel.settingsPage.page="playback"
      break
    case 16: {
      const pref=preference(panel.settingsPage,"follow")
      focused=pref.children.find(c=>c.activeFocusOnTab && c.visible)
      focused.forceActiveFocus()
      const previous=service.prefs.playback.follow
      input.keyClick(Qt.Key_Space,0,1)
      expect(previous!==service.prefs.playback.follow,"Space toggles focused preference")
      service.update("appearance","themeMode","light")
      service.players=[player,other]
      break
    }
    case 17:
      expect(focused?.activeFocus,"focus after theme and player changes")
      panel.settingsPage.page="bar"
      break
    case 18: {
      const pref=preference(panel.settingsPage,"mode")
      focused=pref.children.find(c=>c.visible && c.currentIndex!==undefined)
      focused.forceActiveFocus()
      service.update("appearance","themeMode","dark")
      service.update("bar","maxWidth",260)
      break
    }
    case 19:
      expect(focused?.activeFocus,"combo focus")
      service.update("appearance","motion",false)
      panel.settingsPage.page="privacy"
      panel.settingsPage.confirmation="clear"
      widget.close()
      widget.open()
      expect(!panel.settingsPage?.confirmation,"reduced motion dismissal")
      original=player.uniqueId
      widget.wheel(40)
      widget.wheel(-40)
      widget.wheel(-40)
      widget.wheel(-120)
      expect(player.uniqueId===original+1,"reversal and throttle")
      interval=550
      break
    case 20:
      widget.wheel(45)
      interval=320
      break
    case 21:
      widget.wheel(45)
      expect(player.uniqueId===original+1,"wheel decay")
      const field = editor.createObject(panel)
      field.forceActiveFocus()
      const level = player.volume
      input.keyClick(Qt.Key_M,0,1)
      expect(player.volume===level && field.text.length===1,"text input consumes M")
      field.focus=false
      field.destroy()
      break
    case 22:
      panel.forceActiveFocus()
      input.keyClick(Qt.Key_B,0,1)
      expect(!widget.opened,"B dismisses panel")
      widget.open()
      break
    case 23: {
      const timeline=panel.seek
      player.position=8
      input.mousePress(timeline,40,10,Qt.LeftButton,0,1)
      widget.close()
      widget.open()
      input.mouseRelease(timeline,150,10,Qt.LeftButton,0,1)
      expect(player.position===8,"stale release after reopen")
      stop()
      if (errors) Qt.exit(1)
      else { console.log("RUBATO_PASS regressions"); Qt.quit() }
    }
    }
  }
}
