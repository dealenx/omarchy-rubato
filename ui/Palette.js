// Operates on normalized RGB channels so tests and QML share the same math.
function luminance(c) {
  const linear = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
  return linear(c.r) * 0.2126 + linear(c.g) * 0.7152 + linear(c.b) * 0.0722
}

function contrast(left, right) {
  const a = luminance(left) + 0.05
  const b = luminance(right) + 0.05
  return Math.max(a, b) / Math.min(a, b)
}

function blend(from, to, t) {
  const channel = key => from[key] * (1 - t) + to[key] * t
  return {r: channel("r"), g: channel("g"), b: channel("b")}
}

function accent(colors, background) {
  const white = {r:1, g:1, b:1}
  const black = {r:0, g:0, b:0}
  const target = contrast(background, white) > contrast(background, black) ? white : black
  let best = null
  let score = -Infinity
  for (const c of colors) {
    if (c.a < 0.8) continue
    // Prefer a distinct hue over a dominant black border or white lettering.
    // Account for both the panel tint and the strongest part of the header.
    for (let step = 0; step <= 20; ++step) {
      const adjusted = blend(c, target, step / 20)
      if (contrast(adjusted, background) < 4.5) continue
      const chroma = Math.max(adjusted.r, adjusted.g, adjusted.b) - Math.min(adjusted.r, adjusted.g, adjusted.b)
      const readableTint = contrast(adjusted, blend(background, adjusted, 0.24)) >= 4.5
      const quality = chroma - step * 0.012 + (readableTint ? 0.4 : 0)
      if (quality > score) {
        score = quality
        best = adjusted
      }
      if (readableTint) break
    }
  }
  return best
}
