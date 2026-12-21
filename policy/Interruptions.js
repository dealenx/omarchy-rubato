// Each event yields a new ledger and explicit effects for the service to validate.
function initial() {
  return { seeded: false, seen: {}, pending: {}, claims: {}, expectPlay: {}, due: 0 }
}

function advance(old, rows, now, config, route, manual) {
  const s = initial()
  const actions = []
  const result = { state: s, actions }
  if (!route || config.mode === "disabled") return result
  s.seeded = true
  s.last = now
  s.route = route
  s.mode = config.mode
  s.order = old.order || 0
  const active = rows.filter(r => !config.excludedApplications.includes(r.app))
  for (const r of active) s.seen[r.id] = { playing: r.playing, track: r.track }
  if (!old.seeded || now < old.last || (old.due && now > old.due + 2000) || old.route !== route || old.mode !== config.mode || manual?.kind === "cancel")
    return result

  function wake(at) {
    if (at > now && (!s.due || at < s.due)) s.due = at
  }
  const byId = id => active.find(r => r.id === Number(id))
  const competing = r => active.filter(other => other.id !== r.id && other.playing)
  for (const r of active) {
    const prior = old.seen[r.id]
    const expected = old.expectPlay[r.id]
    // A missed play acknowledgement makes further nested restoration unsafe.
    if (expected && !expected.explicit && !expected.row && !r.playing && now >= expected.expiry)
      return {state: initial(), actions: []}
    const handoff = manual?.kind === "handoff" && manual.id === r.id
    const user = !handoff && manual?.id === r.id
    if (user && manual.kind === "row" && !r.playing) {
      // A row play is independent, including a delayed acknowledgement.
      s.expectPlay[r.id] = { expiry: now + 2000, row: true }
      wake(now + 2000)
    } else if (user && manual.kind === "play") {
      s.expectPlay[r.id] = { expiry: now + 1500, explicit: true }
      wake(now + 1500)
    } else if (!user && expected && !r.playing && expected.expiry > now) {
      s.expectPlay[r.id] = expected
      wake(expected.expiry)
    }
    if (user) continue
    const claim = old.claims[r.id]
    if (claim && r.track === claim.track && !r.browser) {
      if (claim.sent && r.playing && now < claim.deadline) {
        s.claims[r.id] = claim
        wake(claim.deadline)
      } else if (!r.playing && (!claim.sent || now <= claim.deadline) && config.mode === "resume") {
        const held = Object.assign({}, claim, {sent: false})
        if (competing(r).length) held.release = 0
        else held.release = held.release || now + config.resumeDelayMs
        wake(held.release)
        s.claims[r.id] = held
      }
      // A resumed victim is a manual override, never a fresh interruption.
      continue
    }
    if (!r.playing || (expected && !expected.explicit)) continue
    const explicit = handoff || expected?.explicit && expected.expiry >= now
    if (r.browser && config.browserTrigger !== "sustained" && !explicit && !old.pending[r.id]) continue
    if (manual?.kind === "handoff" && !handoff) continue
    if (!handoff && old.pending[r.id]) {
      const pending = old.pending[r.id]
      const victims = pending.victims.filter(v => v.id !== manual?.id && byId(v.id)?.playing
        && byId(v.id).track === v.track)
      if (victims.length && pending.track === r.track)
        s.pending[r.id] = Object.assign({}, pending, {victims})
    } else if (handoff || !prior?.playing) {
      const victims = competing(r).filter(v => old.seen[v.id]?.playing && !v.browser
        && !old.claims[v.id] && v.track != null && v.canPause && (handoff || v.priority <= r.priority))
      if (victims.length) s.pending[r.id] = {
        track: r.track, explicit: handoff, at: now + (r.browser ? 1500 : 600), victims: victims.map(v => ({id: v.id, track: v.track}))
      }
    }
  }
  const candidates = active.filter(r => s.pending[r.id]).sort((a,b) =>
    b.priority - a.priority || s.pending[a.id].at - s.pending[b.id].at || a.id - b.id)
  for (const leader of candidates) {
    const pending = s.pending[leader.id]
    if (now < pending.at) { wake(pending.at); continue }
    delete s.pending[leader.id]
    for (const victim of pending.victims) {
      const v = byId(victim.id)
      if (!v?.playing || v.track !== victim.track || !v.canPause || v.browser
          || (!pending.explicit && v.priority > leader.priority) || s.claims[v.id] || manual?.id === v.id) continue
      s.claims[v.id] = {track: v.track, sent: true, deadline: now + 1500, order: ++s.order, release: 0}
      actions.push({kind: "pause", id: v.id, track: v.track})
      wake(now + 1500)
    }
  }
  const held = active.filter(r => s.claims[r.id] && !s.claims[r.id].sent)
    .sort((a,b) => s.claims[b.id].order - s.claims[a.id].order)
  const next = held[0]
  if (next && !active.some(r => r.playing) && !Object.keys(s.expectPlay).length
      && s.claims[next.id].release && now >= s.claims[next.id].release) {
    delete s.claims[next.id]
    if (next.canPlay) {
      s.expectPlay[next.id] = {expiry: now + 1500, explicit: false}
      actions.push({kind: "play", id: next.id, track: next.track})
      wake(now + 1500)
    } else s.claims = {}
  }
  return result
}

// Isolate a manual transfer without granting a resume claim or discarding
// third-party ownership. A late destination start is not a new interruption.
function isolatePair(old, job, now) {
  const involved = id => Number(id) === job.from || Number(id) === job.to
  const next = Object.assign({}, old, {claims:{}, pending:{}, expectPlay:{}})
  for (const key of ["claims","expectPlay"]) {
    for (const id of Object.keys(old[key])) if (!involved(id)) next[key][id] = old[key][id]
  }
  for (const id of Object.keys(old.pending)) {
    if (involved(id)) continue
    const entry = old.pending[id]
    const victims = entry.victims.filter(v => !involved(v.id))
    if (victims.length) next.pending[id] = Object.assign({},entry,{victims})
  }
  next.expectPlay[job.to] = {expiry:now+2000,row:true}
  return next
}
