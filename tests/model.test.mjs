import test from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { runInNewContext } from "node:vm"

const model = {}
runInNewContext(readFileSync(new URL("../media/SessionModel.js", import.meta.url), "utf8"), model)
const snapshot = (...players) => model.snapshot(players, "Playing", "Paused")
const a = { dbusName: "org.mpris.MediaPlayer2.a", identity: "A", playbackState: "Playing" }
const b = { ...a, dbusName: "org.mpris.MediaPlayer2.b", identity: "B", trackTitle: "Track" }

test("empty, stopped, incomplete and proxy sessions stay hidden", () => {
  assert.equal(snapshot(null, {}, { ...a, playbackState: "Stopped" },
    { ...a, identity: " " }, { ...a, desktopEntry: "playerctld" },
    { ...a, dbusName: "org.mpris.MediaPlayer2.playerctld" }).length, 0)
})
test("playing wins, equivalent players sort independently of titles and discovery order", () => {
  assert.equal(snapshot(b, a)[0].label, "A")
  assert.equal(snapshot({ ...a, trackTitle: "Z" }, b)[0].label, "Z")
  assert.equal(snapshot({ ...a, playbackState: "Paused" }, b)[0].label, "Track")
})
test("bounded single-line plain text preserves international names", () => {
  assert.equal(snapshot({ ...a, trackTitle: "  <img>\n\u202eTrack", trackArtist: "სცენა" })[0].label,
    "სცენა — <img> Track")
  assert.equal(model.clean("x".repeat(100000)).length, 512)
  assert.equal(model.clean({}), "")
})
test("IPC includes counts only", () => {
  const sessions = snapshot(a, { ...b, playbackState: "Paused" })
  assert.equal(JSON.stringify(model.summary(3, sessions)), '{"discovered":3,"playing":1,"paused":1}')
})
