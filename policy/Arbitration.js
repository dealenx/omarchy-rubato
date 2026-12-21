function initial() {
  return { selected: 0, pinned: 0, until: 0, cooldown: 0, since: {}, interactions: {} }
}

function compare(a, b, state) {
  return b.priority - a.priority
    || (state.interactions[b.id] || 0) - (state.interactions[a.id] || 0)
    || state.since[a.id] - state.since[b.id]
    || (a.name < b.name ? -1 : a.name > b.name ? 1 : 0)
}

// One pass per event. A deadline schedules a single reconsideration, never polling.
function decide(previous, rows, now, intent, protection, follow) {
  const s = Object.assign({}, previous, {since: {}, interactions: {}, due: 0})
  function wake(at) {
    if (at > now && (!s.due || at < s.due)) s.due = at
  }
  for (const row of rows) {
    if (row.playing) s.since[row.id] = previous.since[row.id] ?? now
    if (previous.interactions[row.id]) s.interactions[row.id] = previous.interactions[row.id]
  }
  if (!rows.some(r => r.id === s.pinned)) s.pinned = 0
  if (intent && rows.some(r => r.id === intent.id)) {
    if (intent.kind === "pin") s.pinned = s.pinned === intent.id ? 0 : intent.id
    if (intent.kind === "auto") {
      s.until = 0
      s.pinned = 0
    } else {
      s.interactions[intent.id] = now
      s.selected = intent.id
      s.until = now + protection
    }
  }
  const current = rows.find(r => r.id === s.selected)
  if (s.pinned) {
    s.selected = s.pinned
    return s
  }
  if (current && follow === false && intent?.kind !== "auto") return s
  if (current && s.until > now) {
    wake(s.until)
    return s
  }
  if (!current) s.until = 0
  const playing = rows.filter(r => r.playing)
  const ready = playing.filter(r => {
    const stable = s.since[r.id] + (r.browser ? 1500 : 600)
    wake(stable)
    return stable <= now
  })
  const best = ready.sort((a,b) => compare(a,b,s))[0]
  if (current && current.playing && (!best || current.priority >= best.priority || now < s.cooldown)) {
    wake(s.cooldown)
    return s
  }
  const fallback = (playing.length ? playing : rows.slice()).sort((a,b) => compare(a,b,s))[0]
  s.selected = (best || current || fallback)?.id || 0
  if (s.selected !== previous.selected) s.cooldown = now + 1500
  return s
}
