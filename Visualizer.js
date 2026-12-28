// Motion for the progress bar's visualizer. PipeWire gives one loudness figure
// for the speakers, not a spectrum, so the columns share that loudness and each
// takes its own changing portion of it.

var BLOCKS = 4

function choice(value) {
  var s = String(value == null ? "" : value).trim().toLowerCase()
  if (s === "pulse") return "Pulse"
  if (s === "aurora") return "Aurora"
  return "None"
}

function clamp01(value) {
  return Math.max(0, Math.min(1, value))
}

function start() {
  return { energy: 0, ceiling: -20, floor: -40, beat: 0, sinceBeat: 0 }
}

// One step of `dt` seconds. `peak` is on PipeWire's cubic scale, so 60 * log10
// of it is decibels. Loudness is judged against the last few seconds of the
// song, so quiet and heavily compressed tracks both move.
function follow(was, peak, dt) {
  var db = peak > 0 ? Math.max(-60, 60 * Math.log(peak) / Math.LN10) : -60
  var silent = db <= -55
  var ceiling = was.ceiling
  var floor = was.floor
  if (!silent) {
    ceiling = Math.max(db, ceiling - 2 * dt)
    floor = Math.min(db, floor + 6 * dt)
  }
  var range = Math.max(9, ceiling - floor)
  var raw = silent ? 0 : clamp01((db - (ceiling - range)) / range)
  var rate = raw > was.energy ? 22 : 6
  var energy = was.energy + (raw - was.energy) * (1 - Math.exp(-rate * dt))
  if (energy < 0.005) energy = 0

  // The columns rearrange on a beat, or now and then through a steady passage.
  var since = was.sinceBeat + dt
  var hit = (raw - was.energy > 0.22 && since > 0.09) || since > 0.24
  return {
    energy: energy,
    ceiling: ceiling,
    floor: floor,
    beat: hit ? (was.beat + 1) % 100000 : was.beat,
    sinceBeat: hit ? 0 : since
  }
}

function noise(a, b) {
  var x = Math.sin(a * 127.1 + b * 311.7) * 43758.5453
  return x - Math.floor(x)
}

// Column heights, 0 to BLOCKS, fractional while falling. They jump up and drop
// back at a steady rate.
function columns(was, count, now, dt) {
  var out = []
  for (var i = 0; i < count; i++) {
    var share = 0.15 + 0.65 * noise(i, now.beat) + 0.35 * noise(Math.floor(i / 3), now.beat + 0.5)
    var target = Math.min(BLOCKS, now.energy * share * BLOCKS)
    var before = was && was[i] > 0 ? was[i] : 0
    out.push(target > before ? target : Math.max(target, before - 11 * dt))
  }
  return out
}

// Northern lights hanging from the bar: for each ray, how far it reaches down
// and how bright it is, 0 to 1. Slow folds travel along the curtain in both
// directions with finer rays inside them; loudness lengthens and lights it.
function curtain(count, time, energy, presence) {
  var out = []
  for (var i = 0; i < count; i++) {
    var fold = 0.5 + 0.28 * Math.sin(i * 0.23 - time * 0.9) + 0.22 * Math.sin(i * 0.11 + time * 0.55 + 1.7)
    var ray = 0.5 + 0.3 * Math.sin(i * 1.35 + time * 1.6) + 0.2 * Math.sin(i * 2.6 - time * 1.1)
    var shape = clamp01(0.72 * fold * fold * 1.3 + 0.28 * ray)
    out.push({
      reach: presence * clamp01(0.32 + shape * (0.45 + 0.65 * energy)),
      light: presence * clamp01(0.38 + shape * (0.45 + 0.55 * energy))
    })
  }
  return out
}

if (typeof module !== "undefined") {
  module.exports = { BLOCKS: BLOCKS, choice: choice, start: start, follow: follow, columns: columns, curtain: curtain }
}
