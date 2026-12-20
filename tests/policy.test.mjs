import test from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"
import {runInNewContext} from "node:vm"

function load(path) {
  const api = {}
  runInNewContext(readFileSync(new URL("../" + path + ".js", import.meta.url), "utf8"), api)
  return api
}
const arb = load("policy/Arbitration")
const engine = load("policy/Interruptions")
const settings = load("settings/Settings")
const model = load("media/SessionModel")
const a = {id:1, name:"a", app:"spotify", track:1, playing:true, priority:0, canPlay:true, canPause:true}
const b = {...a, id:2, app:"vlc", name:"b"}
const c = {...a, id:3, app:"mpv", name:"c"}
const web = {...b, browser:true}
const pause = r => ({...r, playing:false})
function simulator(overrides = {}) {
  let state = engine.initial()
  const config = {mode:"resume", resumeDelayMs:1500, browserTrigger:"explicit", excludedApplications:[], ...overrides}
  return (now, rows, expected = "", manual, route = "headphones") => {
    const next = engine.advance(state, rows, now, config, route, manual)
    assert.equal(next.actions.map(e => e.kind + e.id).join(","), expected, "at " + now)
    state = next.state
    return state
  }
}
function interrupted(overrides) {
  const step = simulator(overrides)
  step(0,[a])
  step(10,[a,b])
  step(610,[a,b],"pause1")
  step(650,[pause(a),b])
  return step
}
test("pin survives new playback but not instance replacement", () => {
  let s = arb.decide(arb.initial(),[a],0,{kind:"pin",id:1},30000)
  s = arb.decide(s,[pause(a),b],60000)
  assert.equal(s.selected,1)
  s = arb.decide(s,[{...a,id:5},b],60001)
  assert.equal(s.pinned,0)
  assert.equal(s.selected,2)
})
test("incumbency and meaningful selection outrank metadata", () => {
  let s = arb.decide(arb.initial(),[b,a],0)
  assert.equal(s.selected,1)
  s = arb.decide(s,[b,a],3000,{kind:"select",id:2},30000)
  assert.equal(arb.decide(s,[a,pause(b)],32999).selected,2)
  assert.equal(arb.decide(s,[a,pause(b)],33000).selected,1)
  assert.equal(arb.decide(s,[a,{...b,title:"Ad"}],34000).selected,2)
})
test("higher priority browser must stabilize before taking control", () => {
  const rows = [a,{...web,priority:1}]
  let s = arb.decide(arb.initial(),[a],0)
  s = arb.decide(s,rows,2000)
  assert.equal(arb.decide(s,rows,3499).selected,1)
  assert.equal(arb.decide(s,rows,3500).selected,2)
})
test("startup, disabled, transient activity, browser autoplay and exclusions", () => {
  for (const config of [{mode:"disabled"},{excludedApplications:["spotify"]},{}]) {
    const step = simulator(config)
    step(0,[a,b]); step(2000,[a]); step(2100,[a,b]); step(2200,[a])
    step(2500,[a,web]); step(6000,[a,web])
  }
})
test("sustained browser opt-in and explicit handoff follow the same delay", () => {
  for (const optIn of [true,false]) {
    const step = simulator({browserTrigger:optIn ? "sustained" : "explicit"})
    step(0,[a])
    step(5,[a,web],"",optIn ? null : {kind:"handoff",id:2})
    step(1504,[a,web]); step(1505,[a,web],"pause1")
  }
})
test("one restore after confirmation and grace, with no echo", () => {
  const step = interrupted()
  step(700,[pause(a)]); step(2199,[pause(a)]); step(2200,[pause(a)],"play1")
  step(2230,[a]); step(4500,[a])
})
test("no resume on manual override, track replacement, restart, lock, route change or pause-only", () => {
  for (const kind of ["manual","track","restart","lock","route","pause"]) {
    const step = interrupted({mode:kind === "pause" ? "pause" : "resume"})
    const row = pause({...a,track:kind === "track" ? 9 : 1,id:kind === "restart" ? 9 : 1})
    const route = kind === "lock" ? "" : kind === "route" ? "speakers" : "headphones"
    step(710,[row],"",kind === "manual" ? {id:1,kind:"override"} : null,route)
    step(2500,[row],"",null,route)
  }
})
test("nested native interruptions unwind once per episode", () => {
  const step = interrupted()
  step(700,[pause(a),b,c]); step(1300,[pause(a),b,c],"pause2")
  step(1350,[pause(a),pause(b),c]); step(1500,[pause(a),pause(b)])
  step(3000,[pause(a),pause(b)],"play2")
  step(3010,[pause(a),b]); step(4000,[pause(a)]); step(5500,[pause(a)],"play1")
})
test("unacknowledged pause and manual restarts never grant ownership", () => {
  const step = simulator()
  step(0,[a]); step(10,[a,b]); step(610,[a,b],"pause1"); step(2111,[a,b])
  step(2200,[pause(a)]); step(5000,[pause(a)])
  const manual = interrupted()
  manual(670,[a,b]); manual(720,[a]); manual(3000,[a])
})
test("manual action on a pending victim invalidates a later pause", () => {
  const step = simulator()
  step(0,[a]); step(10,[a,b]); step(200,[a,b],"",{kind:"override",id:1}); step(610,[a,b])
})
test("malformed and future settings fail closed", () => {
  for (const raw of [null, 3, {schema:2,privacy:{historyPolicy:"record",historyEnabled:true,remoteArtwork:true}},
    {privacy:{historyPolicy:"never",historyEnabled:true},interruption:{mode:"duck"}}]) {
    const prefs = settings.validate(raw)
    assert.equal(prefs.privacy.historyEnabled,false)
    assert.equal(prefs.privacy.remoteArtwork,false)
    assert.equal(prefs.interruption.mode,"disabled")
  }
  assert.equal(settings.validate({bar:{maxWidth:999}}).bar.maxWidth,480)
})
test("geometry degrades and time labels handle live/long sessions", () => {
  assert.equal(model.mode("full",400,true),"icon")
  assert.equal(model.mode("adaptive",125,false),"compact")
  assert.equal(model.mode("adaptive",210,false),"artwork")
  assert.equal(model.mode("adaptive",260,false),"full")
  assert.equal(model.clock(3601),"1:00:01")
  assert.equal(model.duration({lengthSupported:true,positionSupported:true,length:Infinity}),0)
})
test("ambiguous streams and reused node IDs do not establish identity", () => {
  const matcher = load("policy/StreamMatching")
  const stream = {id:4, node:{}, serial:9, appId:"spotify"}
  assert.equal(matcher.association(stream,[stream],[a]),1)
  assert.equal(matcher.association(stream,[stream,stream],[a]),null)
  assert.equal(matcher.association(stream,[stream],[a,a]),null)
  assert.equal(matcher.association(stream,[stream],[{...a,browser:true}]),null)
  assert.equal(matcher.sameStream(stream,{...stream,node:{}}),false)
  assert.equal(matcher.sameStream(stream,{...stream,serial:10}),false)
  const missing = {...stream, serial:undefined}
  assert.equal(matcher.sameStream(missing,missing),false)
})
test("lost acknowledgements, late timers and pauses during stabilization cannot restore", () => {
  const late = interrupted()
  late(800,[pause(a)])
  late(33000,[pause(a)])
  const stopped = simulator()
  stopped(0,[a])
  stopped(10,[a,b])
  stopped(50,[pause(a),b])
  stopped(70,[a,b])
  stopped(610,[a,b])
})
test("explicit browser start, disabled browser autoplay and metadata-only changes", () => {
  const step = simulator()
  step(0,[a,pause(web)])
  step(5,[a,pause(web)],"",{id:2,kind:"play"})
  step(80,[a,web])
  step(1580,[a,web],"pause1")
  step(1600,[pause(a),web])
  step(1900,[pause(a),{...web,track:3}])
})
test("a new explicit handoff supersedes pending automatic and explicit leaders", () => {
  const step = simulator()
  step(0,[a])
  step(10,[a,b])
  step(30,[a,b],"",{kind:"handoff",id:1})
  step(45,[a,b],"",{kind:"handoff",id:2})
  step(610,[a,b])
  step(630,[a,b])
  step(645,[a,b],"pause1")
})
test("explicit handoff overrides priority even while an automatic proposal is pending", () => {
  const step = simulator()
  const high = {...c,priority:5}
  step(0,[a,high])
  step(10,[a,b,high])
  step(20,[a,b,high],"",{kind:"handoff",id:2})
  step(620,[a,b,high],"pause1,pause3")
})
