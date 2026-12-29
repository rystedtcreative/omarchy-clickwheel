const assert = require("assert")
const Color = require("./Color.js")
const SafeText = require("./SafeText.js")
const Visualizer = require("./Visualizer.js")

assert.deepEqual(SafeText.plain("<img src=\"https://example.invalid/tracker\">", 180), "img src=\"https://example.invalid/tracker\"")
assert.equal(SafeText.plain("a&b<c>\n\td", 180), "abc d")
assert.equal(SafeText.plain("  Hello   there  ", 180), "Hello there")
assert.equal(SafeText.barClip("abcdefghijklmnopqrstuvwxyz", 8), "abcdefg…")
assert.equal(SafeText.artUrl("https://example.com/a.jpg"), "https://example.com/a.jpg")
assert.equal(SafeText.artUrl("file:///tmp/art.jpg"), "file:///tmp/art.jpg")
assert.equal(SafeText.artUrl("javascript:alert(1)"), "")
assert.equal(SafeText.artUrl(""), "")
assert.equal(SafeText.artPath("file:///tmp/my%20art.jpg"), "/tmp/my art.jpg")
assert.equal(SafeText.artPath("https://example.com/a.jpg"), "")
assert.equal(SafeText.artPath("file://localhost/tmp/a.jpg"), "/tmp/a.jpg")
assert.equal(SafeText.remoteArtUrl("https://example.com/a.jpg"), "https://example.com/a.jpg")
assert.equal(SafeText.remoteArtUrl("http://example.com/a.jpg"), "http://example.com/a.jpg")
assert.equal(SafeText.remoteArtUrl("file:///tmp/a.jpg"), "")
assert.equal(SafeText.remoteArtUrl("https://example.com/a b.jpg"), "")
assert.equal(SafeText.remoteArtUrl("javascript:alert(1)"), "")
assert.equal(SafeText.artAllowed("file:///tmp/art.jpg", false), true)
assert.equal(SafeText.artAllowed("https://example.com/a.jpg", false), false)
assert.equal(SafeText.artAllowed("https://example.com/a.jpg", true), true)
assert.equal(SafeText.artAllowed("javascript:alert(1)", true), false)
assert.equal(SafeText.artCacheKey("https://example.com/a.jpg"), SafeText.artCacheKey("https://example.com/a.jpg"))
assert.notEqual(SafeText.artCacheKey("https://example.com/a.jpg"), SafeText.artCacheKey("https://example.com/b.jpg"))
assert.match(SafeText.artCacheKey("https://example.com/a.jpg"), /^[0-9a-f]{8}$/)
var sample = "# ImageMagick pixel enumeration: 5,5,0,255,srgb\n"
for (var n = 0; n < 25; n++) sample += "0,0: (10,20,30)  #0A141E  srgb(10,20,30)\n"
assert.equal(SafeText.magickPixels(sample).length, 100)
var sample16 = "# ImageMagick pixel enumeration: 16,16,0,255,srgb\n"
for (var m = 0; m < 256; m++) sample16 += "0,0: (200,40,60)  #C8283C  srgb(200,40,60)\n"
assert.equal(SafeText.magickPixels(sample16).length, 1024)
assert.equal(SafeText.magickPixels("nope"), null)

const times = SafeText.playerTimes(90, 180)
assert.equal(times.micro, false)
assert.equal(times.position, 90)
assert.equal(times.length, 180)
const micro = SafeText.playerTimes(90e6, 180e6)
assert.equal(micro.micro, true)
assert.equal(micro.position, 90)
assert.equal(micro.length, 180)
assert.equal(SafeText.clock(65), "1:05")
assert.equal(SafeText.clock(-4), "0:00")

const recent = SafeText.remember([], { title: "<b>Song</b>", artist: "A&B", player: "Spotify" })
assert.equal(recent[0].title, "bSong/b")
assert.equal(recent[0].artist, "AB")
const again = SafeText.remember(recent, { title: "<b>Song</b>", artist: "A", player: "Spotify" })
assert.equal(again.length, 1)
assert.equal(again[0].artist, "A")
assert.deepEqual(SafeText.parseRecent("[{\"title\":\"Hi\",\"artist\":\"X\",\"player\":\"P\"},{\"title\":\"<i>no\"}]"), [
  { title: "Hi", artist: "X", player: "P" },
  { title: "ino", artist: "", player: "" }
])
assert.deepEqual(SafeText.parseRecent("not json"), [])
assert.equal(SafeText.sameRecent(recent, recent), true)

assert.equal(SafeText.parsePlace("nope", "DP-1"), null)
assert.equal(SafeText.parsePlace("{\"screens\":{\"DP-1\":{\"nx\":0.2,\"ny\":0.4}}}", ""), null)
assert.deepEqual(SafeText.parsePlace("{\"screens\":{\"DP-1\":{\"nx\":0.2,\"ny\":0.4},\"eDP-1\":{\"nx\":9}}}", "DP-1"), { nx: 0.2, ny: 0.4 })
assert.equal(SafeText.parsePlace("{\"screens\":{\"DP-1\":{\"nx\":0.2,\"ny\":0.4}}}", "eDP-1"), null)
var saved = SafeText.placeDocument("{\"screens\":{\"eDP-1\":{\"nx\":0.1,\"ny\":0.8}}}", "DP-1", 0.33336, 0.5)
assert.deepEqual(JSON.parse(saved).screens["eDP-1"], { nx: 0.1, ny: 0.8 })
assert.deepEqual(JSON.parse(saved).screens["DP-1"], { nx: 0.3334, ny: 0.5 })
assert.equal(SafeText.placeDocument("[]", "", 0.2, 0.2), null)
assert.deepEqual(SafeText.clampBody(-40, 9000, 1600, 900, 200, 400, 8), { x: 8, y: 492 })
assert.deepEqual(SafeText.clampBody(100, 40, 1600, 900, 200, 400, 8), { x: 100, y: 40 })

for (const bad of [undefined, null, "", "big", 0, -20, Infinity]) assert.equal(SafeText.sizePercent(bad), 100)
assert.equal(SafeText.sizePercent("140"), 140)
assert.equal(SafeText.sizePercent(10), 70)
assert.equal(SafeText.sizePercent(900), 250)
assert.equal(SafeText.fitPercent(200, 1600, 900, 254, 438), 200)
assert.equal(SafeText.fitPercent(250, 1600, 876, 254, 438), 200)
assert.equal(SafeText.fitPercent(100, 1600, 200, 254, 438), 70)
assert.equal(SafeText.dragPercent(100, 254, 438, 254, 438), 200)
assert.equal(SafeText.dragPercent(120, 254, 438, 0, 0), 120)
assert.ok(SafeText.dragPercent(100, 254, 438, 40, 0) > 100)
assert.equal(SafeText.dragPercent(100, 254, 438, -900, -900), 70)

const mprisSpotify = { dbusName: "org.mpris.MediaPlayer2.spotify", desktopEntry: "spotify", identity: "Spotify", trackTitle: "Track A", trackArtist: "Artist A", isPlaying: false }
const mprisBrowser = { dbusName: "org.mpris.MediaPlayer2.chromium.instance1", desktopEntry: "chromium", identity: "Chromium", trackTitle: "Track B", trackArtist: "Artist B", isPlaying: true }
const mprisProxy = { dbusName: "org.mpris.MediaPlayer2.playerctld", desktopEntry: "playerctld", identity: "playerctld", trackTitle: "Track B", trackArtist: "Artist B", isPlaying: true }
assert.equal(SafeText.playerKey(mprisSpotify), "org.mpris.MediaPlayer2.spotify")
assert.equal(SafeText.isProxyPlayer(mprisProxy), true)
assert.equal(SafeText.isProxyPlayer(mprisSpotify), false)
assert.deepEqual(SafeText.orderedPlayers([mprisProxy, mprisSpotify, mprisBrowser]).map(SafeText.playerKey), [
  "org.mpris.MediaPlayer2.chromium.instance1",
  "org.mpris.MediaPlayer2.playerctld",
  "org.mpris.MediaPlayer2.spotify"
])
assert.equal(SafeText.activePlayer([mprisProxy, mprisSpotify, mprisBrowser], ""), mprisBrowser)
assert.equal(SafeText.activePlayer([mprisSpotify, { dbusName: "org.mpris.MediaPlayer2.vlc", identity: "VLC", trackTitle: "Clip", isPlaying: false }], "org.mpris.MediaPlayer2.vlc").identity, "VLC")
assert.equal(SafeText.activePlayer([mprisSpotify], "org.mpris.MediaPlayer2.gone"), mprisSpotify)

assert.equal(SafeText.fontChoice(undefined), "Chicago LFL")
assert.equal(SafeText.fontChoice("Chicago LFL"), "Chicago LFL")
assert.equal(SafeText.fontChoice("chicagoflf"), "Chicago LFL")
assert.equal(SafeText.fontChoice("OpenMono Kinky"), "OpenMono Kinky")
assert.equal(SafeText.fontChoice("Omarchy System"), "Omarchy System")
assert.equal(SafeText.fontChoice("system"), "Omarchy System")
assert.equal(SafeText.resolveFont("Chicago LFL", "ChicagoFLF", "OpenMono Kinky", "JetBrainsMono Nerd Font"), "ChicagoFLF")
assert.equal(SafeText.resolveFont("OpenMono Kinky", "ChicagoFLF", "OpenMono Kinky", "JetBrainsMono Nerd Font"), "OpenMono Kinky")
assert.equal(SafeText.resolveFont("Omarchy System", "ChicagoFLF", "OpenMono Kinky", "JetBrainsMono Nerd Font"), "JetBrainsMono Nerd Font")

const red = Color.anodize(1, 0, 0)
const redHsl = Color.rgbToHsl(red[0], red[1], red[2])
assert.ok(redHsl[1] >= 0.34 && redHsl[1] <= 0.79, "saturation stays vibrant yet readable")
assert.ok(redHsl[2] >= 0.28 && redHsl[2] <= 0.47, "lightness stays readable")
assert.ok(red[0] > red[1] && red[0] > red[2], "red stays red")

const pixels = new Array(16 * 16 * 4).fill(0)
for (var i = 0; i < 16 * 16; i++) {
  pixels[i * 4] = 220
  pixels[i * 4 + 1] = 30
  pixels[i * 4 + 2] = 40
  pixels[i * 4 + 3] = 255
}
const picked = Color.sampleGrid(pixels, 16, 16)
assert.ok(picked[0] > picked[1] && picked[0] > picked[2], "sample prefers the red cover")

// Contrasting hues (more crimson than cyan) should pick crimson, not muddy gray.
const split = new Array(16 * 16 * 4).fill(0)
for (var s = 0; s < 16 * 16; s++) {
  if (s < 150) {
    split[s * 4] = 220; split[s * 4 + 1] = 25; split[s * 4 + 2] = 45; split[s * 4 + 3] = 255
  } else {
    split[s * 4] = 25; split[s * 4 + 1] = 200; split[s * 4 + 2] = 220; split[s * 4 + 3] = 255
  }
}
const splitPicked = Color.sampleGrid(split, 16, 16)
const splitHsl = Color.rgbToHsl(splitPicked[0], splitPicked[1], splitPicked[2])
assert.ok(splitHsl[1] > 0.65 && splitPicked[0] > splitPicked[2], "hue bucketing avoids muddy average")

// Mostly black cover with a vibrant blue accent should pick blue.
const accentCover = new Array(16 * 16 * 4).fill(0)
for (var a = 0; a < 16 * 16; a++) {
  if (a < 32) {
    accentCover[a * 4] = 30; accentCover[a * 4 + 1] = 110; accentCover[a * 4 + 2] = 240; accentCover[a * 4 + 3] = 255
  } else {
    accentCover[a * 4] = 15; accentCover[a * 4 + 1] = 15; accentCover[a * 4 + 2] = 15; accentCover[a * 4 + 3] = 255
  }
}
const accentPicked = Color.sampleGrid(accentCover, 16, 16)
assert.ok(accentPicked[2] > 0.7 && accentPicked[2] > accentPicked[0], "vibrant accent beats dark background")

// Monochrome cover should cleanly fall back to neutral gray.
const mono = new Array(16 * 16 * 4).fill(0)
for (var g = 0; g < 16 * 16; g++) {
  mono[g * 4] = 120; mono[g * 4 + 1] = 120; mono[g * 4 + 2] = 120; mono[g * 4 + 3] = 255
}
const monoPicked = Color.sampleGrid(mono, 16, 16)
assert.ok(Math.abs(monoPicked[0] - monoPicked[1]) < 0.01 && Math.abs(monoPicked[1] - monoPicked[2]) < 0.01, "monochrome stays neutral")

// Aurora's palette: three colors, from the cover where it has them.
const hueOf = rgb => Color.rgbToHsl(rgb[0], rgb[1], rgb[2])
const gap = (x, y) => Math.min(Math.abs(x - y), 1 - Math.abs(x - y))
const cover = colors => {
  const out = []
  for (let i = 0; i < 256; i++) out.push(...colors[Math.floor(i * colors.length / 256)], 255)
  return out
}
const three = Color.samplePalette(cover([[220, 30, 40], [30, 200, 60], [40, 70, 230]]), 16, 16).map(hueOf)
for (const want of [0, 1 / 3, 2 / 3]) assert.ok(three.some(c => gap(c[0], want) < 0.05), "each cover hue is kept")
for (const c of three) assert.ok(c[2] > 0.55 && c[2] < 0.75, "aurora colors are bright enough to read")
const single = Color.samplePalette(pixels, 16, 16).map(hueOf)
assert.equal(single.length, 3)
assert.ok(gap(single[0][0], single[1][0]) > 0.05 && gap(single[1][0], single[2][0]) > 0.05, "one-color covers get neighboring shades")
for (const c of Color.samplePalette(mono, 16, 16).map(hueOf)) assert.ok(c[1] < 0.3, "monochrome covers get silver")
assert.equal(Color.samplePalette(null, 0, 0).length, 3)
const themed = Color.themePalette([0.49, 0.51, 0.85], 'bright_cyan = "#ffffff"\nmagenta = "#c89dc1"\ncyan = "#a3bfd1"\n')
assert.ok(Math.abs(themed[1][0] - 0xc8 / 255) < 0.01 && Math.abs(themed[2][2] - 0xd1 / 255) < 0.01, "theme colors are kept as they are")
assert.equal(Color.themePalette([0.49, 0.51, 0.85], "").length, 3)
assert.deepEqual(Color.cycle(themed, 0), Color.cycle(themed, 1))

assert.equal(Visualizer.choice(undefined), "None")
assert.equal(Visualizer.choice("sparkle"), "None")
assert.equal(Visualizer.choice("aurora"), "Aurora")
const manifest = require("./manifest.json").barWidget
for (const option of manifest.schema.find(s => s.key === "visualizer").options) assert.equal(Visualizer.choice(option), option)

// A beat twice a second, loud and then 20 dB quieter: both should move.
for (const gain of [0.8, 0.08]) {
  let motion = Visualizer.start()
  let cols = []
  let low = 1
  let high = 0
  let tallest = 0
  for (let t = 0; t < 12; t += 0.05) {
    motion = Visualizer.follow(motion, Math.cbrt(gain * (0.06 + 0.94 * Math.exp(-(t % 0.5) * 7))), 0.05)
    cols = Visualizer.columns(cols, 30, motion, 0.05)
    assert.ok(cols.every(c => c >= 0 && c <= Visualizer.BLOCKS))
    if (t > 6) {
      low = Math.min(low, motion.energy)
      high = Math.max(high, motion.energy)
      tallest = Math.max(tallest, ...cols)
    }
  }
  assert.ok(high - low > 0.3, "beats show at any level")
  assert.ok(tallest > Visualizer.BLOCKS * 0.6 && new Set(cols.map(Math.round)).size > 1, "columns differ")
  for (let t = 0; t < 2; t += 0.05) {
    motion = Visualizer.follow(motion, 0, 0.05)
    cols = Visualizer.columns(cols, 30, motion, 0.05)
  }
  assert.ok(motion.energy === 0 && cols.every(c => c === 0), "silence settles to the plain bar")
}

const reach = energy => Visualizer.curtain(50, 3, energy, 1).reduce((sum, ray) => sum + ray.reach, 0)
assert.ok(reach(1) > reach(0) * 1.2, "louder music reaches further down")
for (const ray of Visualizer.curtain(50, 3, 1, 1)) assert.ok(ray.reach > 0 && ray.reach <= 1 && ray.light <= 1)
for (const ray of Visualizer.curtain(50, 3, 0, 0)) assert.ok(ray.reach === 0 && ray.light === 0, "a pause draws it back in")

assert.equal(Color.ink(1, 1, 1), "#1a1b1e")
assert.equal(Color.ink(0.1, 0.1, 0.12), "#fbfbfc")

const fs = require("fs")
const os = require("os")
const path = require("path")
const { spawnSync } = require("child_process")

function run(cmd, args, opts) {
  return spawnSync(cmd, args, Object.assign({ encoding: "utf8" }, opts || {}))
}

function probeStdinWrite(helper, dest, contents) {
  const script = [
    "import os, sys, time, pathlib, subprocess",
    "helper, dest, payload = sys.argv[1], sys.argv[2], sys.argv[3]",
    "body = payload.encode()",
    "frame = str(len(body)).encode() + b'\\n' + body",
    "proc = subprocess.Popen(['bash', helper, dest], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)",
    "time.sleep(0.15)",
    "cmds = []",
    "pids = [proc.pid]",
    "seen = set()",
    "while pids:",
    "    pid = pids.pop()",
    "    if pid in seen: continue",
    "    seen.add(pid)",
    "    try: cmds.append(pathlib.Path(f'/proc/{pid}/cmdline').read_bytes().replace(b'\\0', b' ').decode())",
    "    except Exception: pass",
    "    for entry in pathlib.Path('/proc').iterdir():",
    "        if not entry.name.isdigit(): continue",
    "        try: ppid = int((entry / 'stat').read_text().split()[3])",
    "        except Exception: continue",
    "        if ppid == pid: pids.append(int(entry.name))",
    "out, err = proc.communicate(frame, timeout=5)",
    "mode = os.stat(dest).st_mode & 0o777",
    "print(proc.returncode)",
    "print(oct(mode))",
    "print(pathlib.Path(dest).read_text())",
    "print('CMDSTART')",
    "print('\\n'.join(cmds))",
    "if err: sys.stderr.write(err.decode())",
  ].join("\n")
  return run("python3", ["-c", script, helper, dest, contents])
}

function modeOf(file) {
  return fs.statSync(file).mode & 0o777
}

function magickAvailable() {
  return run("bash", ["-lc", "command -v magick >/dev/null"]).status === 0
}

assert.equal(magickAvailable(), true, "magick is required to exercise art-decode.sh")

const work = fs.mkdtempSync(path.join(os.tmpdir(), "clickwheel-test-"))
const artDecode = path.join(__dirname, "art-decode.sh")
const stateWrite = path.join(__dirname, "state-write.sh")

function writeCover(name, args) {
  const dest = path.join(work, name)
  const made = run("magick", args.concat([dest]))
  assert.equal(made.status, 0, made.stderr || ("magick failed for " + name))
  return dest
}

function decodeLocal(src, destName) {
  const dest = path.join(work, destName)
  const result = run("bash", [artDecode, "local", src, dest])
  return { result: result, dest: dest }
}

const jpeg = writeCover("cover.jpg", ["-size", "48x32", "xc:red"])
const png = writeCover("cover.png", ["-size", "40x40", "xc:green"])
const webp = writeCover("cover.webp", ["-size", "36x36", "xc:blue"])
const gif = writeCover("cover.gif", ["-size", "28x28", "xc:yellow"])
const frameA = writeCover("frame-a.png", ["-size", "24x24", "xc:red"])
const frameB = writeCover("frame-b.png", ["-size", "24x24", "xc:blue"])
const animated = path.join(work, "anim.gif")
assert.equal(run("magick", [frameA, frameB, animated]).status, 0)

for (const [src, destName] of [[jpeg, "out-jpeg.png"], [png, "out-png.png"], [webp, "out-webp.png"], [gif, "out-gif.png"]]) {
  const decoded = decodeLocal(src, destName)
  assert.equal(decoded.result.status, 0, decoded.result.stderr || decoded.result.stdout)
  assert.equal(decoded.result.stdout.trim(), decoded.dest)
  assert.equal(fs.existsSync(decoded.dest), true)
  assert.equal(modeOf(decoded.dest), 0o600)
  const kind = run("magick", ["identify", "-format", "%m %n", decoded.dest])
  assert.equal(kind.stdout.trim(), "PNG 1")
}

const first = decodeLocal(animated, "out-anim.png")
assert.equal(first.result.status, 0, first.result.stderr)
const pixel = run("magick", [first.dest, "-format", "%[pixel:p{0,0}]", "info:"])
assert.match(pixel.stdout, /srgba?\(255,0,0/)
const frames = run("magick", ["identify", "-format", "%n", first.dest])
assert.equal(frames.stdout.trim(), "1")

const bmp = writeCover("cover.bmp", ["-size", "16x16", "xc:white"])
const svg = path.join(work, "cover.svg")
fs.writeFileSync(svg, "<svg xmlns='http://www.w3.org/2000/svg' width='16' height='16'></svg>")
const textJpg = path.join(work, "not-an-image.jpg")
fs.writeFileSync(textJpg, "this is not a jpeg")
const huge = path.join(work, "huge.jpg")
fs.writeFileSync(huge, Buffer.concat([Buffer.from([0xff, 0xd8, 0xff]), Buffer.alloc(5242880)]))

for (const src of [bmp, svg, textJpg, huge]) {
  const decoded = decodeLocal(src, "rejected-" + path.basename(src) + ".png")
  assert.notEqual(decoded.result.status, 0, "expected rejection for " + src)
  assert.equal(fs.existsSync(decoded.dest), false)
}

const hangDir = fs.mkdtempSync(path.join(os.tmpdir(), "clickwheel-hang-"))
const hangMagick = path.join(hangDir, "magick")
fs.writeFileSync(hangMagick, "#!/bin/bash\nsleep 30\n")
fs.chmodSync(hangMagick, 0o755)
const hung = run("bash", [artDecode, "local", jpeg, path.join(work, "hung.png")], {
  env: Object.assign({}, process.env, { PATH: hangDir + ":" + process.env.PATH }),
  timeout: 15000
})
assert.notEqual(hung.status, 0)
assert.equal(hung.signal, null)
assert.equal(fs.existsSync(path.join(work, "hung.png")), false)

function stdinFrame(contents) {
  const body = Buffer.from(String(contents), "utf8")
  return Buffer.concat([Buffer.from(String(body.length) + "\n", "utf8"), body])
}

function writeState(dest, contents, opts) {
  return run("bash", [stateWrite, dest], Object.assign({ input: stdinFrame(contents) }, opts || {}))
}

const qml = fs.readFileSync(path.join(__dirname, "BarWidget.qml"), "utf8")
assert.match(qml, /stateProc\.command = \["bash", stateScript, next\.path\]/)
assert.doesNotMatch(qml, /stateProc\.command = \["bash", stateScript, next\.path, next\.text\]/)
assert.match(qml, /stdinEnabled: true/)
assert.match(qml, /write\(root\.utf8ByteLength\(body\) \+ "\\n" \+ body\)/)
assert.doesNotMatch(qml, /firstPartyServiceFor|serviceFor\s*\(\s*["']omarchy\./)

const history = path.join(work, "state", "clickwheel-recent.json")
fs.mkdirSync(path.dirname(history), { recursive: true })
fs.writeFileSync(history, "[]", { mode: 0o644 })
fs.chmodSync(history, 0o644)
const secretTitle = "SecretTitleXYZ"
const secretArtist = "SecretArtistXYZ"
const historyJson = JSON.stringify([{ title: secretTitle, artist: secretArtist, player: "Spotify" }])
const previousUmask = process.umask(0)
const wrote = writeState(history, historyJson)
process.umask(previousUmask)
assert.equal(wrote.status, 0, wrote.stderr)
assert.equal(fs.readFileSync(history, "utf8"), historyJson)
assert.equal(modeOf(history), 0o600)

const argvRejected = run("bash", [stateWrite, history, historyJson], { input: stdinFrame(historyJson) })
assert.notEqual(argvRejected.status, 0)
assert.equal(fs.readFileSync(history, "utf8"), historyJson)

const liveDest = path.join(work, "state", "live-recent.json")
const live = probeStdinWrite(stateWrite, liveDest, historyJson)
assert.equal(live.status, 0, live.stderr)
const liveLines = live.stdout.split("\n")
assert.equal(liveLines[0], "0")
assert.equal(liveLines[1], "0o600")
assert.equal(liveLines[2], historyJson)
const liveCmd = live.stdout.split("CMDSTART\n")[1] || ""
assert.equal(liveCmd.indexOf(secretTitle), -1, "title leaked into argv: " + liveCmd)
assert.equal(liveCmd.indexOf(secretArtist), -1, "artist leaked into argv: " + liveCmd)
assert.equal(liveCmd.indexOf(historyJson), -1, "history JSON leaked into argv: " + liveCmd)
assert.equal(modeOf(liveDest), 0o600)

const fresh = path.join(work, "state", "clickwheel-notice.json")
const created = writeState(fresh, "{\"seen\":true}\n")
assert.equal(created.status, 0, created.stderr)
assert.equal(modeOf(fresh), 0o600)

const chmodFail = fs.mkdtempSync(path.join(os.tmpdir(), "clickwheel-nochmod-"))
fs.writeFileSync(path.join(chmodFail, "chmod"), "#!/bin/bash\nexit 1\n")
fs.chmodSync(path.join(chmodFail, "chmod"), 0o755)
const chmodHistory = path.join(work, "state", "chmod-fail.json")
const chmodWrote = writeState(chmodHistory, "[{\"title\":\"Private\"}]", {
  env: Object.assign({}, process.env, { PATH: chmodFail + ":" + process.env.PATH })
})
assert.equal(chmodWrote.status, 0, chmodWrote.stderr)
assert.equal(modeOf(chmodHistory), 0o600)

const initDir = path.join(work, "init")
const initHistory = path.join(initDir, "clickwheel-recent.json")
fs.mkdirSync(initDir, { recursive: true })
fs.writeFileSync(initHistory, "[]", { mode: 0o644 })
fs.chmodSync(initHistory, 0o644)
const init = run("bash", ["-c",
  "umask 077\n" +
  "for file in \"$@\"; do\n" +
  "  dir=$(dirname -- \"$file\")\n" +
  "  mkdir -p -- \"$dir\" || exit 1\n" +
  "  chmod 700 -- \"$dir\" 2>/dev/null || true\n" +
  "  if [[ -L $file ]]; then rm -f -- \"$file\"; fi\n" +
  "  if [[ -f $file ]]; then\n" +
  "    tmp=$(mktemp -- \"$dir/.cw.XXXXXX\") || exit 1\n" +
  "    cat -- \"$file\" > \"$tmp\" || exit 1\n" +
  "    mv -f -- \"$tmp\" \"$file\" || exit 1\n" +
  "  elif [[ ! -e $file ]]; then\n" +
  "    set -o noclobber\n" +
  "    : >\"$file\"\n" +
  "    set +o noclobber\n" +
  "  fi\n" +
  "done\n",
  "clickwheel-private", initHistory])
assert.equal(init.status, 0, init.stderr)
assert.equal(modeOf(initHistory), 0o600)
fs.rmSync(chmodFail, { recursive: true, force: true })

fs.rmSync(work, { recursive: true, force: true })
fs.rmSync(hangDir, { recursive: true, force: true })

console.log("clickwheel tests ok")
