const assert = require("assert")
const Color = require("./Color.js")
const SafeText = require("./SafeText.js")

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

assert.equal(Color.ink(1, 1, 1), "#1a1b1e")
assert.equal(Color.ink(0.1, 0.1, 0.12), "#fbfbfc")

console.log("clickwheel tests ok")
