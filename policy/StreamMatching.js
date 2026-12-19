// Associations describe the mixer. No inferred association grants write access.
function association(stream, streams, sessions) {
  const key = stream.appId?.toLowerCase()
  if (!key) return null
  if (streams.filter(s => s.appId?.toLowerCase() === key).length !== 1) return null
  const matches = sessions.filter(s => s.app === key && !s.browser)
  return matches.length === 1 ? matches[0].id : null
}

function sameStream(a, b) {
  return !!a?.node && a.serial != null && a.serial !== "" && a.node === b.node && a.id === b.id && a.serial === b.serial
}
