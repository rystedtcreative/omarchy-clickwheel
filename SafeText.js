// Track titles, artist names, and player names arrive from other programs.
// Anything shown in the bar, a tooltip, or the iPod screen goes through here
// so markup is not left for a text item to interpret.

function plain(value, maxLen) {
  var s = String(value == null ? "" : value)
  s = s.replace(/[\u0000-\u001f\u007f]/g, " ")
  s = s.replace(/[<>&]/g, "")
  s = s.replace(/\s+/g, " ").trim()
  var cap = maxLen > 0 ? maxLen : 180
  if (s.length > cap) s = s.slice(0, cap).trim()
  return s
}

function barClip(value, maxLen) {
  var s = plain(value, 200)
  var cap = maxLen > 0 ? maxLen : 36
  if (s.length <= cap) return s
  return s.slice(0, cap - 1).trim() + "…"
}

// MPRIS art is a local file or an https URL. Anything else is dropped.
function artUrl(value) {
  var s = String(value == null ? "" : value).trim()
  if (!s || s.length > 2048) return ""
  if (s.indexOf("file:") === 0 || s.indexOf("https://") === 0 || s.indexOf("http://") === 0) return s
  return ""
}

// A local path magick can read.
function artPath(url) {
  var s = String(url || "")
  if (s.indexOf("file://") !== 0) return ""
  var rest = s.slice("file://".length)
  if (rest.indexOf("localhost") === 0) rest = rest.slice("localhost".length)
  if (rest.charAt(0) !== "/") return ""
  try { rest = decodeURIComponent(rest) } catch (e) { return "" }
  if (rest.indexOf("\0") !== -1 || rest.indexOf("\n") !== -1) return ""
  return rest
}

// A validated http(s) URL that curl can fetch and pipe into magick.
function remoteArtUrl(url) {
  var s = String(url || "").trim()
  if (!s || s.length > 2048) return ""
  if (s.indexOf("https://") !== 0 && s.indexOf("http://") !== 0) return ""
  if (/[\u0000-\u0020\u007f]/.test(s)) return ""
  return s
}

// Local covers are always eligible. Remote covers need the opt-in setting.
function artAllowed(url, remoteArtwork) {
  if (artPath(url) !== "") return true
  return remoteArtwork === true && remoteArtUrl(url) !== ""
}

// Stable cache name for one cover URL. Not a security hash; the decoder
// still checks the file before anything displays it.
function artCacheKey(url) {
  var s = String(url || "")
  var h = 5381
  for (var i = 0; i < s.length; i++) h = ((h << 5) + h + s.charCodeAt(i)) >>> 0
  return ("00000000" + h.toString(16)).slice(-8)
}

function magickPixels(text) {
  var pixels = []
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length && pixels.length < 1024 * 4; i++) {
    var match = lines[i].match(/\((\d+),(\d+),(\d+)/)
    if (!match) continue
    pixels.push(Number(match[1]), Number(match[2]), Number(match[3]), 255)
  }
  if (pixels.length < 25 * 4) return null
  return pixels
}

// Quickshell reports seconds. A length past a day is microseconds.
function playerTimes(rawPos, rawLen) {
  var pos = Number(rawPos)
  var len = Number(rawLen)
  if (!isFinite(pos) || pos < 0) pos = 0
  if (!isFinite(len) || len < 0) len = 0
  var micro = len > 86400 || pos > 86400
  var scale = micro ? 1000000 : 1
  return { micro: micro, position: pos / scale, length: len / scale }
}

function clock(seconds) {
  var s = Math.floor(Number(seconds) || 0)
  if (!isFinite(s) || s < 0) s = 0
  var m = Math.floor(s / 60)
  var r = s % 60
  return m + ":" + (r < 10 ? "0" : "") + r
}

function row(value) {
  if (!value || typeof value !== "object") return null
  var title = plain(value.title, 180)
  if (!title) return null
  return {
    title: title,
    artist: plain(value.artist, 180),
    player: plain(value.player, 80)
  }
}

function parseRecent(text) {
  var data
  try { data = JSON.parse(String(text || "")) } catch (e) { return [] }
  if (!Array.isArray(data)) return []
  var out = []
  for (var i = 0; i < data.length && out.length < 20; i++) {
    var item = row(data[i])
    if (item) out.push(item)
  }
  return out
}

function sameRecent(a, b) {
  if (!a || !b || a.length !== b.length) return false
  for (var i = 0; i < a.length; i++) {
    if (a[i].title !== b[i].title || a[i].artist !== b[i].artist || a[i].player !== b[i].player) return false
  }
  return true
}

function placeEntry(value) {
  if (!value || typeof value !== "object" || Array.isArray(value)) return null
  var nx = Number(value.nx)
  var ny = Number(value.ny)
  if (!isFinite(nx) || !isFinite(ny)) return null
  if (nx < -0.25 || nx > 1.25 || ny < -0.25 || ny > 1.25) return null
  return { nx: nx, ny: ny }
}

// Where the iPod body sits, as a fraction of each screen. A bad file, a bad
// screen name, or a fraction that cannot be a position yields nothing.
function parsePlace(text, screenName) {
  var key = String(screenName || "")
  if (!key || key.length > 64) return null
  var data
  try { data = JSON.parse(String(text || "")) } catch (e) { return null }
  if (!data || typeof data !== "object" || Array.isArray(data)) return null
  if (!data.screens || typeof data.screens !== "object" || Array.isArray(data.screens)) return null
  return placeEntry(data.screens[key])
}

// Merge one screen into the saved document. Other screens stay. At most eight
// screens are kept, and the one just written is always one of them.
function placeDocument(existingText, screenName, nx, ny) {
  var key = String(screenName || "")
  var entry = placeEntry({ nx: nx, ny: ny })
  if (!key || key.length > 64 || !entry) return null
  entry.nx = Math.round(entry.nx * 10000) / 10000
  entry.ny = Math.round(entry.ny * 10000) / 10000
  var data = {}
  try {
    var parsed = JSON.parse(String(existingText || ""))
    if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) data = parsed
  } catch (e) { data = {} }
  var screens = {}
  var previous = data.screens
  if (previous && typeof previous === "object" && !Array.isArray(previous)) {
    var names = Object.keys(previous)
    for (var i = 0; i < names.length; i++) {
      var name = names[i]
      if (name === key || name.length > 64) continue
      var kept = placeEntry(previous[name])
      if (kept) screens[name] = { nx: Math.round(kept.nx * 10000) / 10000, ny: Math.round(kept.ny * 10000) / 10000 }
    }
  }
  var stale = Object.keys(screens)
  while (stale.length > 7) {
    delete screens[stale[0]]
    stale = Object.keys(screens)
  }
  screens[key] = entry
  return JSON.stringify({ screens: screens })
}

// Keep the iPod body on the screen. x and y are the body's top-left.
function clampBody(x, y, screenW, screenH, bodyW, bodyH, margin) {
  var m = Math.max(0, Number(margin) || 0)
  var maxX = Math.max(m, Number(screenW) - Number(bodyW) - m)
  var maxY = Math.max(m, Number(screenH) - Number(bodyH) - m)
  var bx = Number(x)
  var by = Number(y)
  if (!isFinite(bx)) bx = m
  if (!isFinite(by)) by = m
  return {
    x: Math.max(m, Math.min(bx, maxX)),
    y: Math.max(m, Math.min(by, maxY))
  }
}

// ClickWheel's size setting, in percent of the standard size.
var SIZE_MIN = 70
var SIZE_MAX = 250

function sizePercent(value) {
  var n = Number(value)
  if (value === null || value === "" || !isFinite(n) || n <= 0) return 100
  return Math.max(SIZE_MIN, Math.min(SIZE_MAX, n))
}

// The nearest allowed size whose body, baseW by baseH at 100, fits the room.
// Room too small for the minimum still gets the minimum.
function fitPercent(percent, roomW, roomH, baseW, baseH) {
  var fit = Math.min(Number(roomW) / baseW, Number(roomH) / baseH) * 100
  var n = sizePercent(percent)
  return isFinite(fit) ? Math.max(SIZE_MIN, Math.min(n, fit)) : n
}

// The size a corner drag asks for. outX and outY point away from the body;
// the drag is measured along the diagonal, so either direction alone works.
function dragPercent(percent, bodyW, bodyH, outX, outY) {
  var grown = 1 + (outX * bodyW + outY * bodyH) / (bodyW * bodyW + bodyH * bodyH)
  return Math.max(SIZE_MIN, Math.min(SIZE_MAX, percent * grown))
}

function playerKey(player) {
  if (!player) return ""
  return String(player.dbusName || player.desktopEntry || player.identity || "")
}

function isProxyPlayer(player) {
  var dbusName = String(player && player.dbusName || "").toLowerCase()
  var desktopEntry = String(player && player.desktopEntry || "").toLowerCase()
  return dbusName.indexOf("playerctld") !== -1 || desktopEntry === "playerctld"
}

function hasPlayerMetadata(player) {
  return !!(player && (player.trackTitle || player.trackArtist || player.identity || player.desktopEntry))
}

function playerSortLabel(player) {
  if (!player) return ""
  return String(player.trackTitle || player.identity || player.desktopEntry || "")
}

function orderedPlayers(players) {
  var src = players && typeof players.length === "number" ? players : []
  var list = []
  for (var i = 0; i < src.length; i++) {
    var p = src[i]
    if (hasPlayerMetadata(p)) list.push(p)
  }
  list.sort(function(a, b) {
    if (!!a.isPlaying !== !!b.isPlaying) return a.isPlaying ? -1 : 1
    var proxyA = isProxyPlayer(a)
    var proxyB = isProxyPlayer(b)
    if (proxyA !== proxyB) return proxyA ? 1 : -1
    return playerSortLabel(a).localeCompare(playerSortLabel(b))
  })
  return list
}

function activePlayer(players, preferredKey) {
  var list = orderedPlayers(players)
  var key = String(preferredKey || "")
  var preferred = null
  var playing = null
  var playingProxy = null
  var idle = null
  var idleProxy = null

  for (var i = 0; i < list.length; i++) {
    var p = list[i]
    var proxy = isProxyPlayer(p)
    if (key !== "" && !preferred && playerKey(p) === key) preferred = p
    if (p.isPlaying) {
      if (!proxy && !playing) playing = p
      else if (proxy && !playingProxy) playingProxy = p
    }
    if (p.trackTitle || p.trackArtist) {
      if (!proxy && !idle) idle = p
      else if (proxy && !idleProxy) idleProxy = p
    }
  }

  if (preferred && preferred.isPlaying) return preferred
  if (playing) return playing
  if (playingProxy) return playingProxy
  if (preferred) return preferred
  return idle || idleProxy || null
}

function fontChoice(value) {
  var s = String(value == null ? "" : value).trim().toLowerCase()
  if (s === "openmono" || s === "openmono kinky") return "OpenMono Kinky"
  if (s === "system" || s === "omarchy" || s === "omarchy system" || s === "omarchy system font") return "Omarchy System"
  return "Chicago LFL"
}

function resolveFont(choice, chicagoFamily, openMonoFamily, systemFamily) {
  var key = fontChoice(choice)
  if (key === "OpenMono Kinky") return String(openMonoFamily || "").trim() || "OpenMono Kinky"
  if (key === "Omarchy System") return String(systemFamily || "").trim() || "Adwaita Sans"
  return String(chicagoFamily || "").trim() || "ChicagoFLF"
}

function remember(list, entry) {
  var next = row(entry)
  var kept = []
  var src = Array.isArray(list) ? list : []
  if (!next) {
    for (var j = 0; j < src.length && kept.length < 20; j++) {
      var keep = row(src[j])
      if (keep) kept.push(keep)
    }
    return kept
  }
  for (var i = 0; i < src.length && kept.length < 19; i++) {
    var item = row(src[i])
    if (!item) continue
    if (item.title === next.title && item.player === next.player) continue
    kept.push(item)
  }
  return [next].concat(kept)
}

if (typeof module !== "undefined") {
  module.exports = {
    plain: plain,
    barClip: barClip,
    artUrl: artUrl,
    artPath: artPath,
    remoteArtUrl: remoteArtUrl,
    artAllowed: artAllowed,
    artCacheKey: artCacheKey,
    magickPixels: magickPixels,
    playerTimes: playerTimes,
    clock: clock,
    parseRecent: parseRecent,
    sameRecent: sameRecent,
    parsePlace: parsePlace,
    placeDocument: placeDocument,
    clampBody: clampBody,
    sizePercent: sizePercent,
    fitPercent: fitPercent,
    dragPercent: dragPercent,
    playerKey: playerKey,
    isProxyPlayer: isProxyPlayer,
    orderedPlayers: orderedPlayers,
    activePlayer: activePlayer,
    fontChoice: fontChoice,
    resolveFont: resolveFont,
    remember: remember
  }
}
