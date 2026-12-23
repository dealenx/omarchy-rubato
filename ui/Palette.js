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
  // Quantization averages vivid colors with neutral pixels. Restore some
  // chroma in muted swatches, retaining both the hue and text contrast.
  if (best) {
    const hi = Math.max(best.r,best.g,best.b), lo = Math.min(best.r,best.g,best.b)
    if (hi-lo > 0.08 && hi-lo < 0.45) {
      const pivot = (hi+lo)/2
      const gain = Math.min(1.85,0.45/(hi-lo))
      const channel = v => Math.min(1, Math.max(0,pivot+(v-pivot)*gain+(target===white ? 0.035 : -0.02)))
      const vivid = {r:channel(best.r),g:channel(best.g),b:channel(best.b)}
      if (contrast(vivid,background)>=4.5 && contrast(vivid,blend(background,vivid,0.24))>=4.5) return vivid
    }
  }
  return best
}

// The header sits over the wash. Keep the accent on controls unchanged.
function headerInk(ink, surface, opacity) {
  const end = luminance(surface) < 0.179 ? 1 : 0
  for (let step = 0; step < 20; step++) {
    const tone = blend(ink, {r:end,g:end,b:end}, step/20)
    if (contrast(blend(surface,tone,opacity),surface) >= 4.8) return tone
  }
  return {r:end,g:end,b:end}
}
