// A user-directed transfer is a single play acknowledgement followed by a
// single pause. No automatic resume claim is created for an explicit pause.
function begin(from, to, now, route, pinned) {
  if (!from?.playing || !from.canPause || !to || from.id === to.id || pinned ||
      (!to.playing && !to.canPlay) || from.track == null || to.track == null) return null
  return {from: from.id, to: to.id, oldTrack: from.track, newTrack: to.track,
          route, start: now, deadline: now + 2000}
}

function check(job, rows, now, route, selected, pinned) {
  if (!job || pinned || now < job.start || now >= job.deadline ||
      route !== job.route || job.from !== selected) return "cancel"
  const source = rows.find(r => r.id === job.from)
  const target = rows.find(r => r.id === job.to)
  if (!source || source.track !== job.oldTrack || !target || target.track !== job.newTrack ||
      (source.playing && !source.canPause) || (!target.playing && !target.canPlay)) return "cancel"
  if (job.pausing) return !target.playing ? "cancel" : source.playing ? "wait" : "complete"
  if (!source.playing) return "cancel"
  return target.playing ? "pause" : "wait"
}
