// Album-art color, reduced the way the phone iPod's anodized shell is:
// a weighted sample of the cover, then a hue that stays metal rather than neon.

function clamp(value, lo, hi) {
  return Math.max(lo, Math.min(hi, value))
}

function smoothstep(edge0, edge1, x) {
  var t = clamp((x - edge0) / (edge1 - edge0), 0, 1)
  return t * t * (3 - 2 * t)
}

function rgbToHsl(r, g, b) {
  var mx = Math.max(r, g, b)
  var mn = Math.min(r, g, b)
  var l = (mx + mn) * 0.5
  var d = mx - mn
  if (d < 0.0001) return [0, 0, l]
  var s = d / (1 - Math.abs(2 * l - 1))
  var h = 0
  if (mx === r) h = ((g - b) / d) % 6
  else if (mx === g) h = (b - r) / d + 2
  else h = (r - g) / d + 4
  if (h < 0) h += 6
  return [h / 6, s, l]
}

function hue2rgb(p, q, t) {
  t = t - Math.floor(t)
  if (t < 1 / 6) return p + (q - p) * 6 * t
  if (t < 0.5) return q
  if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6
  return p
}

function hslToRgb(h, s, l) {
  if (s < 0.0001) return [l, l, l]
  var q = l < 0.5 ? l * (1 + s) : l + s - l * s
  var p = 2 * l - q
  return [
    hue2rgb(p, q, h + 1 / 3),
    hue2rgb(p, q, h),
    hue2rgb(p, q, h - 1 / 3)
  ]
}

// r, g, b in 0..1. Returns r, g, b in 0..1.
function anodize(r, g, b) {
  var hsl = rgbToHsl(r, g, b)
  if (hsl[1] < 0.10) {
    hsl[1] = hsl[1] * 0.5
    hsl[2] = clamp(hsl[2], 0.24, 0.44)
  } else {
    hsl[1] = clamp(Math.pow(hsl[1], 0.82), 0.34, 0.78)
    hsl[2] = clamp(hsl[2], 0.28, 0.46)
  }
  return hslToRgb(hsl[0], hsl[1], hsl[2])
}

// RGBA bytes, row-major. Buckets chromatic pixels by hue so contrasting colors
// don't average into muddy gray, and ignores neutral backgrounds when vibrant
// pixels exist. Falls back to the neutral average for monochrome covers.
function sampleGrid(data, width, height) {
  var fallback = [0.45, 0.47, 0.5]
  if (!data || !(width > 0) || !(height > 0)) return fallback

  var hues = hueBins(data, width, height)
  var best = -1
  for (var k = 0; k < hues.bins.length; k++) {
    if (hues.bins[k].score > (best < 0 ? 0 : hues.bins[best].score)) best = k
  }
  if (best >= 0 && hues.bins[best].score > 0.001) return hues.bins[best].rgb
  return hues.neutral || fallback
}

// Chromatic pixels by hue: each bin's weight and average color, with a share of
// its neighbors. `neutral` is the average over everything, or null.
function hueBins(data, width, height) {
  var B = 18
  var binW = new Array(B).fill(0)
  var binR = new Array(B).fill(0)
  var binG = new Array(B).fill(0)
  var binB = new Array(B).fill(0)

  var neuR = 0
  var neuG = 0
  var neuB = 0
  var neuW = 0

  var cols = Math.min(width, 16)
  var rows = Math.min(height, 16)
  for (var iy = 0; iy < rows; iy++) {
    var sy = rows === height ? iy : Math.min(height - 1, Math.floor((iy + 0.5) * height / rows))
    for (var ix = 0; ix < cols; ix++) {
      var sx = cols === width ? ix : Math.min(width - 1, Math.floor((ix + 0.5) * width / cols))
      var i = (sy * width + sx) * 4
      var r = (data[i] || 0) / 255
      var g = (data[i + 1] || 0) / 255
      var b = (data[i + 2] || 0) / 255

      var lum = 0.299 * r + 0.587 * g + 0.114 * b
      var nw = 0.2 + smoothstep(0.08, 0.30, lum) * (1 - smoothstep(0.70, 0.92, lum))
      neuR += r * nw
      neuG += g * nw
      neuB += b * nw
      neuW += nw

      var hsl = rgbToHsl(r, g, b)
      var h = hsl[0]
      var s = hsl[1]
      var l = hsl[2]
      var chroma = Math.max(r, g, b) - Math.min(r, g, b)
      if (s < 0.16 || chroma < 0.08 || l < 0.08 || l > 0.92) continue

      var w = Math.pow(s, 1.8) * Math.pow(chroma, 1.2)
        * smoothstep(0.06, 0.22, l) * (1 - smoothstep(0.78, 0.94, l))
      if (w <= 0) continue

      var bin = Math.floor(h * B) % B
      binW[bin] += w
      binR[bin] += r * w
      binG[bin] += g * w
      binB[bin] += b * w
    }
  }

  var bins = []
  for (var k = 0; k < B; k++) {
    var p = (k - 1 + B) % B
    var n = (k + 1) % B
    var score = binW[k] + 0.35 * binW[p] + 0.35 * binW[n]
    bins.push({
      score: score,
      rgb: score > 0 ? [
        (binR[k] + 0.35 * binR[p] + 0.35 * binR[n]) / score,
        (binG[k] + 0.35 * binG[p] + 0.35 * binG[n]) / score,
        (binB[k] + 0.35 * binB[p] + 0.35 * binB[n]) / score
      ] : null
    })
  }
  return {
    bins: bins,
    neutral: neuW < 0.001 ? null : [neuR / neuW, neuG / neuW, neuB / neuW]
  }
}

var SILVER = [[0.60, 0.62, 0.66], [0.92, 0.93, 0.95], [0.74, 0.77, 0.82]]

function hueGap(a, b) {
  var d = Math.abs(a - b) % 1
  return Math.min(d, 1 - d)
}

// Bright enough to glow over the darkened cover, where the shell's anodized
// tones would sink into it.
function glow(rgb) {
  var hsl = rgbToHsl(rgb[0], rgb[1], rgb[2])
  return hslToRgb(hsl[0], clamp(hsl[1], 0.55, 0.92), clamp(hsl[2], 0.58, 0.72))
}

// Tops a list of one or two colors up to three with neighboring hues.
function fillPalette(colors) {
  var out = colors.slice(0, 3)
  if (out.length === 0) return SILVER.slice()
  var base = rgbToHsl(out[0][0], out[0][1], out[0][2])
  if (base[1] < 0.10 && out.length === 1) return SILVER.slice()
  var turns = [0.09, -0.09, 0.18]
  for (var i = 0; i < turns.length && out.length < 3; i++) {
    var hue = base[0] + turns[i]
    var clear = true
    for (var j = 1; j < out.length; j++) {
      if (hueGap(hue, rgbToHsl(out[j][0], out[j][1], out[j][2])[0]) < 0.06) clear = false
    }
    if (clear) out.push(hslToRgb(hue - Math.floor(hue), base[1], base[2]))
  }
  while (out.length < 3) out.push(mix(out[0], [1, 1, 1], 0.4))
  return out
}

// Three colors from the cover, its strongest hues at least 60 degrees apart.
function samplePalette(data, width, height) {
  if (!data || !(width > 0) || !(height > 0)) return SILVER.slice()
  var bins = hueBins(data, width, height).bins.filter(function(bin) { return bin.score > 0.001 })
  bins.sort(function(a, b) { return b.score - a.score })
  var picked = []
  for (var i = 0; i < bins.length && picked.length < 3; i++) {
    if (bins[i].score < bins[0].score * 0.03) break
    var hue = rgbToHsl(bins[i].rgb[0], bins[i].rgb[1], bins[i].rgb[2])[0]
    var apart = picked.every(function(rgb) { return hueGap(hue, rgbToHsl(rgb[0], rgb[1], rgb[2])[0]) >= 0.16 })
    if (apart) picked.push(bins[i].rgb)
  }
  return fillPalette(picked.map(glow))
}

function parseHex(value) {
  var m = /^#([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i.exec(String(value || ""))
  return m ? [parseInt(m[1], 16) / 255, parseInt(m[2], 16) / 255, parseInt(m[3], 16) / 255] : null
}

// The theme's accent, magenta and cyan, from the text of its colors.toml. Only
// lightness is held to a readable range, so the colors stay the theme's own.
function themePalette(accent, toml) {
  var colors = [accent]
  var names = ["magenta", "cyan"]
  for (var i = 0; i < names.length; i++) {
    var m = new RegExp("^\\s*" + names[i] + "\\s*=\\s*[\"'](#[0-9a-fA-F]{6})[\"']", "m").exec(String(toml || ""))
    if (m) colors.push(parseHex(m[1]))
  }
  return fillPalette(colors.map(function(rgb) {
    var hsl = rgbToHsl(rgb[0], rgb[1], rgb[2])
    return hslToRgb(hsl[0], hsl[1], clamp(hsl[2], 0.52, 0.82))
  }))
}

// A point on the loop through these colors; whole numbers are the same point.
function cycle(colors, at) {
  var t = (at - Math.floor(at)) * colors.length
  var i = Math.floor(t) % colors.length
  return mix(colors[i], colors[(i + 1) % colors.length], smoothstep(0, 1, t - Math.floor(t)))
}

function mix(a, b, t) {
  return [
    a[0] + (b[0] - a[0]) * t,
    a[1] + (b[1] - a[1]) * t,
    a[2] + (b[2] - a[2]) * t
  ]
}

// Ink that stays readable on a highlight of this color. Channels are 0..1.
function ink(r, g, b) {
  var lum = 0.299 * r + 0.587 * g + 0.114 * b
  return lum > 0.62 ? "#1a1b1e" : "#fbfbfc"
}

if (typeof module !== "undefined") {
  module.exports = {
    anodize: anodize,
    sampleGrid: sampleGrid,
    samplePalette: samplePalette,
    themePalette: themePalette,
    cycle: cycle,
    mix: mix,
    ink: ink,
    rgbToHsl: rgbToHsl
  }
}
