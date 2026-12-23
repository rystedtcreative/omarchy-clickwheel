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

  var bestBin = -1
  var bestScore = 0
  for (var k = 0; k < B; k++) {
    var prev = (k - 1 + B) % B
    var next = (k + 1) % B
    var score = binW[k] + 0.35 * binW[prev] + 0.35 * binW[next]
    if (score > bestScore) {
      bestScore = score
      bestBin = k
    }
  }

  if (bestBin >= 0 && bestScore > 0.001) {
    var p = (bestBin - 1 + B) % B
    var n = (bestBin + 1) % B
    var totalW = binW[bestBin] + 0.35 * binW[p] + 0.35 * binW[n]
    var sumR = binR[bestBin] + 0.35 * binR[p] + 0.35 * binR[n]
    var sumG = binG[bestBin] + 0.35 * binG[p] + 0.35 * binG[n]
    var sumB = binB[bestBin] + 0.35 * binB[p] + 0.35 * binB[n]
    return [sumR / totalW, sumG / totalW, sumB / totalW]
  }

  if (neuW < 0.001) return fallback
  return [neuR / neuW, neuG / neuW, neuB / neuW]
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
    mix: mix,
    ink: ink,
    rgbToHsl: rgbToHsl
  }
}
