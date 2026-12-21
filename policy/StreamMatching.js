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

// Keep a live stream's number when another duplicate leaves or sorts ahead.
function numbered(rows, previous) {
  const retained = rows.map(row => previous.find(p => sameStream(row,p) && p.label === row.label)?.number)
  return rows.map((row,i) => {
    let number = retained[i]
    if (!number) {
      number = 1
      while (rows.some((other,j) => other.label === row.label && retained[j] === number)) number++
      retained[i] = number
    }
    const duplicate = rows.some(other => other !== row && other.label === row.label)
    return Object.assign({},row,{number,duplicate})
  })
}
