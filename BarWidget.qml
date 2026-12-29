import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Color.js" as Color
import "SafeText.js" as SafeText
import "Visualizer.js" as Visualizer

// A nostalgic now playing widget. The bar shows the track. The popup is a retro
// anodized music player with curved corners, drop shadow, LCD screen, and click wheel:
// play, skip, volume, players, recent tracks, and an album-colored shell.
BarWidget {
  id: root
  moduleName: "io.github.rystedtcreative.clickwheel"
  readonly property bool acceptsUnderFullscreen: true

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  FontLoader {
    id: chicagoFontLoader
    source: Qt.resolvedUrl("fonts/ChicagoFLF.ttf")
  }
  FontLoader {
    id: openMonoRegularLoader
    source: Qt.resolvedUrl("fonts/OpenMonoKinky-Regular.ttf")
  }
  FontLoader {
    id: openMonoBoldLoader
    source: Qt.resolvedUrl("fonts/OpenMonoKinky-Bold.ttf")
  }

  readonly property string iconFont: root.bar ? root.bar.fontFamily : Style.font.family
  readonly property string fontChoice: SafeText.fontChoice(setting("font", "Chicago LFL"))
  readonly property string fontLabel: {
    if (fontChoice === "OpenMono Kinky") return strings.t("font.openmono")
    if (fontChoice === "Omarchy System") return strings.t("font.system")
    return strings.t("font.chicago")
  }
  readonly property string chicagoFontFamily: chicagoFontLoader.status === FontLoader.Ready ? chicagoFontLoader.name : "ChicagoFLF"
  readonly property string openMonoFontFamily: openMonoRegularLoader.status === FontLoader.Ready ? openMonoRegularLoader.name : "OpenMono Kinky"
  readonly property string systemFont: Style.font.family || (root.bar ? root.bar.fontFamily : "Adwaita Sans")
  readonly property string ipodFont: SafeText.resolveFont(fontChoice, chicagoFontFamily, openMonoFontFamily, systemFont)

  property string preferredPlayerKey: ""
  readonly property var mprisPlayers: Mpris.players ? Mpris.players.values : []
  readonly property var sourcePlayers: SafeText.orderedPlayers(mprisPlayers)
  readonly property var player: SafeText.activePlayer(sourcePlayers, preferredPlayerKey)

  readonly property bool hasTrack: !!(player && (player.trackTitle || player.trackArtist))
  readonly property bool isPlaying: !!(player && player.isPlaying)
  readonly property string title: SafeText.plain(player && player.trackTitle ? player.trackTitle : "", 180)
  readonly property string artist: SafeText.plain(player && player.trackArtist ? player.trackArtist : "", 180)
  readonly property string album: SafeText.plain(player && player.trackAlbum ? player.trackAlbum : "", 180)
  readonly property string safeArt: SafeText.artUrl(player && player.trackArtUrl ? player.trackArtUrl : "")
  readonly property bool canSeek: !!(player && player.canSeek)
  readonly property string playerName: SafeText.plain(player ? (player.identity || player.desktopEntry || "") : "", 80)

  readonly property var battery: UPower.displayDevice
  readonly property bool batteryPresent: !!(battery && battery.isPresent)
  readonly property real batteryLevel: batteryPresent ? Math.max(0, Math.min(1, battery.percentage)) : 0

  readonly property var sink: Pipewire.defaultAudioSink
  readonly property bool outputMuted: !!(sink && sink.audio && sink.audio.muted)
  readonly property string speakerName: {
    if (!sink) return strings.t("speaker")
    var name = SafeText.plain(sink.description || sink.nickname || sink.name || "", 48)
    return name !== "" ? name : strings.t("speaker")
  }
  readonly property real outputLevel: {
    if (sink && sink.audio) return sink.audio.muted ? 0 : Math.max(0, Math.min(1, sink.audio.volume))
    if (player && player.volumeSupported) return Math.max(0, Math.min(1, player.volume))
    return 0
  }
  readonly property string volumeGlyph: {
    if (outputMuted || outputLevel <= 0.001) return "\u{F075F}"
    if (outputLevel < 0.34) return "\u{F057F}"
    if (outputLevel < 0.67) return "\u{F0580}"
    return "\u{F057E}"
  }

  readonly property bool dynamicColor: {
    var value = setting("dynamicColor", true)
    return value !== false && value !== "false" && value !== 0
  }
  readonly property bool alwaysOnTop: {
    var value = setting("alwaysOnTop", false)
    return value === true || value === "true" || value === 1
  }
  readonly property bool remoteArtwork: {
    var value = setting("remoteArtwork", false)
    return value === true || value === "true" || value === 1
  }
  // Percent of the standard size. resizeLive stands in for it during a drag.
  property real resizeLive: 0
  readonly property real zoom: {
    var percent = resizeLive > 0 ? resizeLive : SafeText.sizePercent(setting("size", 100))
    var screen = popup.screen
    if (!screen) return percent / 100
    return SafeText.fitPercent(percent, screen.width - popup.edgeMargin * 2, screen.height - popup.edgeMargin * 2,
      Style.spaceReal(254), Style.spaceReal(438)) / 100
  }
  onZoomChanged: if (popupOpen) settlePlace()
  // Style.space and font sizes at ClickWheel's own size. Laying it out again at
  // each size, rather than scaling the item, keeps text and hairlines sharp.
  function ps(px) { return Math.max(1, Math.round(Style.spaceReal(px) * zoom)) }
  function fontPx(px) { return Math.max(1, Math.round(px * zoom)) }
  readonly property string visualizer: Visualizer.choice(setting("visualizer", "None"))
  readonly property string visualizerLabel: strings.t("visualizer." + visualizer.toLowerCase())
  property string themeToml: ""
  property var artPalette: []
  // Aurora's three colors follow the same rule as the shell.
  readonly property var palette: {
    if (dynamicColor && artLive && artPalette.length === 3) return artPalette
    var accent = Commons.Color.accent
    return Color.themePalette([accent.r, accent.g, accent.b], themeToml)
  }
  readonly property color themeShell: {
    var accent = Commons.Color.accent
    var background = Commons.Color.background
    var rgb = Color.mix([accent.r, accent.g, accent.b], [background.r, background.g, background.b], 0.56)
    return Qt.rgba(rgb[0], rgb[1], rgb[2], 1)
  }
  readonly property color menuInk: Color.ink(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b)

  property bool popupOpen: false
  readonly property bool opened: popupOpen
  property string screenName: "now"
  property int sel: 0
  property int topIndex: 0
  property bool showingVolume: false
  property bool artLive: false
  property color sampledColor: themeShell
  property color shellColor: shownShell
  readonly property color shownShell: dynamicColor && artLive ? sampledColor : themeShell
  property bool positionMicro: false
  property real playheadBase: 0
  property double playheadAt: 0
  property int tick: 0
  property var recent: []
  property bool historyReady: false
  property string notedTrack: ""
  property string sampledPath: ""
  property string displayArt: ""
  property string artSource: ""
  property bool artPending: false
  property bool colorPending: false
  property bool remoteNoticeSeen: false
  property bool noticeReady: false
  readonly property bool remoteArtHeld: SafeText.remoteArtUrl(safeArt) !== "" && !remoteArtwork
  readonly property bool showRemoteNotice: popupOpen && screenName === "now" && remoteArtHeld && noticeReady && !remoteNoticeSeen
  property real menuWheelAccum: 0
  property bool scrubbing: false
  property real scrubFraction: 0

  readonly property string historyPath: Quickshell.env("HOME") + "/.local/state/omarchy/clickwheel-recent.json"
  readonly property string placePath: Quickshell.env("HOME") + "/.local/state/omarchy/clickwheel-place.json"
  readonly property string noticePath: Quickshell.env("HOME") + "/.local/state/omarchy/clickwheel-notice.json"
  readonly property string artCacheDir: Quickshell.env("HOME") + "/.cache/omarchy/clickwheel/art"
  readonly property string artScript: SafeText.artPath(Qt.resolvedUrl("art-decode.sh").toString())
  readonly property string stateScript: SafeText.artPath(Qt.resolvedUrl("state-write.sh").toString())
  property var pendingState: []
  property string statePayload: ""
  readonly property string placeScreen: {
    var window = button && button.QsWindow ? button.QsWindow.window : null
    var screen = window && window.screen ? window.screen : null
    return screen && screen.name ? String(screen.name) : ""
  }
  property bool placeCustom: false
  property bool placeFromUser: false
  property bool placeGrabbed: false
  property bool placeMoved: false
  property bool moving: false
  property real placeNx: 0
  property real placeNy: 0
  property string placeText: ""
  property real grabGlobalX: 0
  property real grabGlobalY: 0
  property real grabBodyX: 0
  property real grabBodyY: 0
  property real grabBodyW: 0
  property real grabBodyH: 0
  property real grabPercent: 100
  readonly property string barLabel: {
    if (!hasTrack) return ""
    return artist !== "" ? title + "  ·  " + artist : title
  }
  readonly property string barTitle: {
    if (!hasTrack) return ""
    return title !== "" ? title : artist
  }
  readonly property bool tooltipHovered: barHover.containsMouse
  readonly property string tooltipText: root.popupOpen ? "" : (barLabel !== "" ? SafeText.plain(barLabel, 180) : strings.t("tooltip.idle"))
  readonly property real trackLength: {
    if (!player || !player.lengthSupported) return 0
    return SafeText.playerTimes(0, player.length).length
  }
  readonly property real trackPos: {
    var _tick = tick
    var extra = 0
    if (popupOpen && player && player.isPlaying) {
      var rate = player.rate > 0 ? player.rate : 1
      extra = (Date.now() - playheadAt) / 1000 * rate
    }
    var pos = playheadBase + extra
    if (trackLength > 0) return Math.min(trackLength, Math.max(0, pos))
    return Math.max(0, pos)
  }
  readonly property real displayPos: scrubbing && trackLength > 0 ? scrubFraction * trackLength : trackPos
  readonly property string screenTitle: {
    if (screenName === "players") return strings.t("screen.players")
    if (screenName === "recent") return strings.t("screen.recent")
    if (screenName === "controls") return strings.t("screen.controls")
    if (screenName === "settings") return strings.t("screen.settings")
    if (screenName === "font") return strings.t("screen.font")
    if (screenName === "visualizer") return strings.t("screen.visualizer")
    if (screenName === "menu") return strings.t("screen.menu")
    return strings.t("screen.now")
  }
  readonly property var currentItems: {
    if (screenName === "menu") return menuItems
    if (screenName === "players") return playerItems
    if (screenName === "recent") return recentItems
    if (screenName === "controls") return controlItems
    if (screenName === "settings") return settingItems
    if (screenName === "font") return fontItems
    if (screenName === "visualizer") return visualizerItems
    return []
  }
  function sortMenu(items) {
    return items.slice().sort(function(a, b) {
      return String(a.label || "").localeCompare(String(b.label || ""))
    })
  }
  function menuIndexFor(items, arg) {
    for (var i = 0; i < items.length; i++) {
      if (items[i] && items[i].arg === arg) return i
    }
    return 0
  }
  readonly property var menuItems: sortMenu([
    { label: strings.t("menu.now"), kind: "now" },
    { label: strings.t("menu.players"), kind: "open", arg: "players" },
    { label: strings.t("menu.recent"), kind: "open", arg: "recent" },
    { label: strings.t("menu.controls"), kind: "open", arg: "controls" },
    { label: strings.t("menu.speakers"), kind: "output", sub: speakerName },
    { label: strings.t("menu.settings"), kind: "open", arg: "settings" }
  ])
  readonly property var settingItems: sortMenu([
    { label: strings.t("menu.dynamic"), kind: "color", sub: dynamicColor ? strings.t("state.on") : strings.t("state.off") },
    { label: strings.t("menu.remote"), kind: "remote", sub: remoteArtwork ? strings.t("state.on") : strings.t("state.off") },
    { label: strings.t("menu.top"), kind: "top", sub: alwaysOnTop ? strings.t("state.on") : strings.t("state.off") },
    { label: strings.t("menu.font"), kind: "open", arg: "font", sub: fontLabel },
    { label: strings.t("menu.visualizer"), kind: "open", arg: "visualizer", sub: visualizerLabel }
  ])
  readonly property var visualizerItems: sortMenu([
    { label: strings.t("visualizer.none"), kind: "visualizer", arg: "None", sub: visualizer === "None" ? "✓" : "" },
    { label: strings.t("visualizer.pulse"), kind: "visualizer", arg: "Pulse", sub: visualizer === "Pulse" ? "✓" : "" },
    { label: strings.t("visualizer.aurora"), kind: "visualizer", arg: "Aurora", sub: visualizer === "Aurora" ? "✓" : "" }
  ])
  readonly property var fontItems: sortMenu([
    { label: strings.t("font.chicago"), kind: "font", arg: "Chicago LFL", sub: fontChoice === "Chicago LFL" ? "✓" : "", fontFamily: chicagoFontFamily },
    { label: strings.t("font.openmono"), kind: "font", arg: "OpenMono Kinky", sub: fontChoice === "OpenMono Kinky" ? "✓" : "", fontFamily: openMonoFontFamily },
    { label: strings.t("font.system"), kind: "font", arg: "Omarchy System", sub: fontChoice === "Omarchy System" ? "✓" : "", fontFamily: systemFont }
  ])
  readonly property var playerItems: {
    var list = sourcePlayers
    var out = []
    for (var i = 0; i < list.length && out.length < 12; i++) {
      var entry = list[i]
      if (!entry) continue
      var key = SafeText.playerKey(entry) || String(i)
      out.push({
        label: SafeText.plain(entry.trackTitle || entry.identity || entry.desktopEntry || strings.t("player"), 120),
        sub: SafeText.plain(entry.trackArtist || entry.identity || "", 80),
        kind: "player",
        arg: key
      })
    }
    if (out.length === 0) out.push({ label: strings.t("empty.players"), kind: "none" })
    return out
  }
  readonly property var recentItems: {
    var out = []
    for (var i = 0; i < recent.length; i++) {
      out.push({
        label: recent[i].title,
        sub: recent[i].artist !== "" ? recent[i].artist : recent[i].player,
        kind: "recent"
      })
    }
    if (out.length === 0) out.push({ label: strings.t("empty.recent"), kind: "none" })
    return out
  }
  readonly property var controlItems: {
    var out = []
    if (hasTrack) out.push({ label: isPlaying ? strings.t("menu.pause") : strings.t("menu.play"), kind: "toggle" })
    if (canSeek) {
      out.push({ label: strings.t("menu.back"), kind: "seek", arg: -15 })
      out.push({ label: strings.t("menu.ahead"), kind: "seek", arg: 30 })
    }
    if (out.length === 0) out.push({ label: strings.t("empty.controls"), kind: "none" })
    return out.length > 1 ? sortMenu(out) : out
  }
  readonly property int rowH: ps(27)
  readonly property int menuRows: Math.max(1, Math.floor(menuArea.height / rowH))
  readonly property var shownItems: {
    var out = []
    var start = topIndex
    for (var i = 0; i < menuRows && start + i < currentItems.length; i++) out.push(currentItems[start + i])
    return out
  }

  function screenInfo() {
    var window = button && button.QsWindow ? button.QsWindow.window : null
    if (!window || !window.screen || window.screen.width < 1 || window.screen.height < 1) return null
    return { window: window, screen: window.screen }
  }

  // The bar window is only the strip. Its origin is the screen's top-left,
  // except a bottom or right bar, whose window sits on that edge.
  function windowOrigin(info) {
    var x = 0
    var y = 0
    if (info && root.bar) {
      if (root.bar.position === "bottom") y = Math.max(0, info.screen.height - info.window.height)
      else if (root.bar.position === "right") x = Math.max(0, info.screen.width - info.window.width)
    }
    return { x: x, y: y }
  }

  function clampScreen(sx, sy) {
    var info = screenInfo()
    if (!info) return null
    var body = SafeText.clampBody(sx, sy, info.screen.width, info.screen.height, popup.ipodW, popup.ipodH, popup.edgeMargin)
    return { x: body.x, y: body.y, info: info }
  }

  // Where the iPod first appears: just off the bar icon, in screen pixels.
  function defaultBody() {
    var info = screenInfo()
    if (!info || !root.bar) return null
    var localX = button.width / 2 - popup.ipodW / 2
    var localY = button.height + popup.edgeMargin
    if (root.bar.position === "bottom") {
      localY = -popup.ipodH - popup.edgeMargin
    } else if (root.bar.position === "left") {
      localX = button.width + popup.edgeMargin
      localY = button.height / 2 - popup.ipodH / 2
    } else if (root.bar.position === "right") {
      localX = -popup.ipodW - popup.edgeMargin
      localY = button.height / 2 - popup.ipodH / 2
    }
    var point = info.window.contentItem.mapFromItem(button, localX, localY)
    var origin = windowOrigin(info)
    return clampScreen(point.x + origin.x, point.y + origin.y)
  }

  function savedBody() {
    var info = screenInfo()
    if (!info) return null
    return clampScreen(placeNx * info.screen.width, placeNy * info.screen.height)
  }

  // The iPod is drawn inside a screen-sized window, so this moves it now.
  // A popup anchor only takes effect the next time the window is mapped.
  function settlePlace() {
    if (moving) return
    var placed = placeCustom ? savedBody() : defaultBody()
    if (!placed) return
    popup.bodyX = placed.x
    popup.bodyY = placed.y
  }

  function applySavedPlace() {
    if (placeFromUser || moving || placeScreen === "") return
    var place = SafeText.parsePlace(placeText, placeScreen)
    if (!place) return
    if (placeCustom && place.nx === placeNx && place.ny === placeNy) return
    placeNx = place.nx
    placeNy = place.ny
    placeCustom = true
    if (popupOpen) settlePlace()
  }

  function savePlace() {
    if (!placeCustom || placeScreen === "") return
    var next = SafeText.placeDocument(placeText, placeScreen, placeNx, placeNy)
    if (!next || next === placeText) return
    placeText = next
    placeFile.setText(next)
  }

  function beginPlaceDrag(item, mouse) {
    var g = item.mapToGlobal(mouse.x, mouse.y)
    if (!g || !isFinite(g.x) || !isFinite(g.y)) return
    grabGlobalX = g.x
    grabGlobalY = g.y
    grabBodyX = popup.bodyX
    grabBodyY = popup.bodyY
    grabBodyW = popup.ipodW
    grabBodyH = popup.ipodH
    grabPercent = zoom * 100
    placeGrabbed = true
    placeMoved = false
  }

  function updatePlaceDrag(item, mouse) {
    if (!placeGrabbed || !(mouse.buttons & Qt.LeftButton)) return
    var g = item.mapToGlobal(mouse.x, mouse.y)
    if (!g || !isFinite(g.x) || !isFinite(g.y)) return
    var dx = g.x - grabGlobalX
    var dy = g.y - grabGlobalY
    if (!placeMoved) {
      if (dx * dx + dy * dy < 16) return
      placeMoved = true
      placeFromUser = true
      moving = true
    }
    var placed = clampScreen(grabBodyX + dx, grabBodyY + dy)
    if (!placed || !placed.info) return
    popup.bodyX = placed.x
    popup.bodyY = placed.y
    placeNx = placed.x / placed.info.screen.width
    placeNy = placed.y / placed.info.screen.height
    placeCustom = true
  }

  function endPlaceDrag() {
    var moved = placeMoved
    placeGrabbed = false
    placeMoved = false
    moving = false
    if (!moved) return
    savePlace()
  }

  // Resize from the corner at cx, cy (-1 or 1 each way). The opposite corner
  // stays where it was when the drag began, and ClickWheel stops at the screen edge.
  function resizeTo(percent, cx, cy) {
    var info = screenInfo()
    if (!info) return
    var right = grabBodyX + grabBodyW
    var bottom = grabBodyY + grabBodyH
    var roomW = cx > 0 ? info.screen.width - popup.edgeMargin - grabBodyX : right - popup.edgeMargin
    var roomH = cy > 0 ? info.screen.height - popup.edgeMargin - grabBodyY : bottom - popup.edgeMargin
    resizeLive = SafeText.fitPercent(percent, roomW, roomH, Style.spaceReal(254), Style.spaceReal(438))
    var placed = clampScreen(cx > 0 ? grabBodyX : right - popup.ipodW, cy > 0 ? grabBodyY : bottom - popup.ipodH)
    if (!placed) return
    popup.bodyX = placed.x
    popup.bodyY = placed.y
    placeNx = placed.x / info.screen.width
    placeNy = placed.y / info.screen.height
    placeCustom = true
  }

  function updateResize(item, mouse, cx, cy) {
    if (!placeGrabbed || !(mouse.buttons & Qt.LeftButton)) return
    var g = item.mapToGlobal(mouse.x, mouse.y)
    if (!g || !isFinite(g.x) || !isFinite(g.y)) return
    var dx = g.x - grabGlobalX
    var dy = g.y - grabGlobalY
    if (!placeMoved) {
      if (dx * dx + dy * dy < 16) return
      placeMoved = true
      placeFromUser = true
      moving = true
    }
    resizeTo(SafeText.dragPercent(grabPercent, grabBodyW, grabBodyH, dx * cx, dy * cy), cx, cy)
  }

  function endResize(cx, cy) {
    var moved = placeMoved
    if (moved) saveSize(resizeLive, cx, cy)
    placeGrabbed = false
    placeMoved = false
    moving = false
  }

  // Settle on a whole percent, the form the setting keeps.
  function saveSize(percent, cx, cy) {
    resizeTo(Math.floor(percent), cx, cy)
    writeSetting("size", SafeText.sizePercent(Math.floor(resizeLive)))
    resizeLive = 0
    savePlace()
  }

  function resetSize(cx, cy) {
    placeFromUser = true
    moving = true
    saveSize(100, cx, cy)
    moving = false
  }

  function open() {
    screenName = "now"
    sel = 0
    topIndex = 0
    settlePlace()
    popupOpen = true
    syncPlayhead()
  }
  function close() { popupOpen = false }
  function toggle() { if (popupOpen) close(); else open() }

  function syncPlayhead() {
    if (!player) {
      playheadBase = 0
      playheadAt = Date.now()
      return
    }
    var times = SafeText.playerTimes(player.position, player.lengthSupported ? player.length : 0)
    positionMicro = times.micro
    playheadBase = times.position
    playheadAt = Date.now()
  }

  function togglePlay() {
    if (!player) return
    if (player.isPlaying && player.canPause) player.pause()
    else if (!player.isPlaying && player.canPlay) player.play()
    else if (player.canTogglePlaying) player.togglePlaying()
    else if (player.canPlay) player.play()
    else if (player.canPause) player.pause()
  }
  function goNext() {
    if (player && player.canGoNext) player.next()
  }
  function goPrevious() {
    if (player && player.canGoPrevious) player.previous()
  }
  function seekBy(seconds) {
    if (!player || !player.canSeek) return
    player.seek(positionMicro ? seconds * 1000000 : seconds)
    syncPlayhead()
  }
  function seekTo(fraction) {
    if (!player || !player.canSeek || trackLength <= 0) return
    var seconds = Math.max(0, Math.min(1, fraction)) * trackLength
    player.position = positionMicro ? seconds * 1000000 : seconds
    syncPlayhead()
  }
  function raisePlayer() {
    if (player && player.raise) player.raise()
  }
  function choosePlayer(key) {
    preferredPlayerKey = String(key || "")
    goNow()
  }
  function openSpeakers() {
    if (!alwaysOnTop) close()
    if (bar && typeof bar.run === "function") bar.run("omarchy-shell shell summon omarchy.audio ''")
  }
  function writeSetting(name, value) {
    var entry = { id: moduleName }
    for (var key in settings) if (key !== "id") entry[key] = settings[key]
    entry[name] = value
    settings = entry
    if (bar && bar.shell && typeof bar.shell.updateEntryInline === "function")
      bar.shell.updateEntryInline(moduleName, entry)
  }
  function setDynamic(on) { writeSetting("dynamicColor", on) }
  function setAlwaysOnTop(on) { writeSetting("alwaysOnTop", on) }
  function setFont(choice) { writeSetting("font", SafeText.fontChoice(choice)) }
  function setVisualizer(choice) { writeSetting("visualizer", Visualizer.choice(choice)) }
  function setRemoteArtwork(on) {
    writeSetting("remoteArtwork", on)
    if (on) dismissRemoteNotice()
    refreshArt()
  }
  function utf8ByteLength(value) {
    var s = String(value)
    var n = 0
    for (var i = 0; i < s.length; i++) {
      var c = s.charCodeAt(i)
      if (c < 0x80) n += 1
      else if (c < 0x800) n += 2
      else if (c >= 0xD800 && c <= 0xDBFF) {
        n += 4
        i++
      } else n += 3
    }
    return n
  }
  function writePrivateState(path, text) {
    if (stateScript === "" || path === "") return
    pendingState = pendingState.concat([{ path: path, text: String(text) }])
    flushPrivateState()
  }
  function flushPrivateState() {
    if (stateProc.running || pendingState.length === 0) return
    var next = pendingState[0]
    pendingState = pendingState.slice(1)
    statePayload = next.text
    stateProc.command = ["bash", stateScript, next.path]
    stateProc.running = true
  }
  function dismissRemoteNotice() {
    if (remoteNoticeSeen) return
    remoteNoticeSeen = true
    writePrivateState(noticePath, "{\"seen\":true}\n")
  }
  function goNow() {
    screenName = "now"
    sel = 0
    topIndex = 0
  }
  function clampScroll() {
    if (sel >= topIndex + menuRows) topIndex = sel - menuRows + 1
    else if (sel < topIndex) topIndex = sel
    var maxTop = Math.max(0, currentItems.length - menuRows)
    if (topIndex > maxTop) topIndex = maxTop
    if (topIndex < 0) topIndex = 0
  }
  function menuPressed() {
    var where = screenName
    if (where === "now") {
      screenName = "menu"
      sel = 0
      topIndex = 0
      idleTimer.restart()
    } else if (where === "menu") {
      goNow()
    } else if (where === "font" || where === "visualizer") {
      screenName = "settings"
      sel = menuIndexFor(settingItems, where)
      topIndex = 0
      clampScroll()
      idleTimer.restart()
    } else {
      screenName = "menu"
      sel = menuIndexFor(menuItems, where)
      topIndex = 0
      clampScroll()
      idleTimer.restart()
    }
  }
  function moveSelection(dir) {
    var count = currentItems.length
    if (count === 0) return
    var next = Math.max(0, Math.min(count - 1, sel + dir))
    if (next === sel) return
    sel = next
    clampScroll()
    idleTimer.restart()
  }
  function activate(item) {
    if (!item || item.kind === "none") return
    idleTimer.restart()
    if (item.kind === "now") goNow()
    else if (item.kind === "open") {
      screenName = item.arg
      sel = 0
      topIndex = 0
    } else if (item.kind === "output") openSpeakers()
    else if (item.kind === "player") choosePlayer(item.arg)
    else if (item.kind === "toggle") togglePlay()
    else if (item.kind === "seek") seekBy(item.arg)
    else if (item.kind === "color") setDynamic(!dynamicColor)
    else if (item.kind === "remote") setRemoteArtwork(!remoteArtwork)
    else if (item.kind === "top") setAlwaysOnTop(!alwaysOnTop)
    else if (item.kind === "font") setFont(item.arg)
    else if (item.kind === "visualizer") setVisualizer(item.arg)
    else if (item.kind === "recent") raisePlayer()
  }
  function nudgeVolume(dir) {
    if (sink && sink.audio) {
      if (sink.audio.muted) sink.audio.muted = false
      sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + dir * 0.05))
    } else if (player && player.volumeSupported) {
      player.volume = Math.max(0, Math.min(1, player.volume + dir * 0.05))
    } else {
      return
    }
    showingVolume = true
    volumeTimer.restart()
  }
  function noteTrack() {
    if (!historyReady || !hasTrack || title === "") return
    var sig = title + "\u001f" + playerName
    if (sig === notedTrack) return
    notedTrack = sig
    var next = SafeText.remember(recent, { title: title, artist: artist || album, player: playerName })
    if (SafeText.sameRecent(next, recent)) return
    recent = next
    writePrivateState(historyPath, JSON.stringify(next))
  }
  function onWheelZone(zone) {
    if (zone === "menu") menuPressed()
    else if (zone === "play") togglePlay()
    else if (zone === "prev") goPrevious()
    else if (zone === "next") goNext()
    else if (zone === "center") {
      if (screenName === "now" && showRemoteNotice) dismissRemoteNotice()
      else if (screenName === "now") togglePlay()
      else activate(currentItems[Math.max(0, Math.min(currentItems.length - 1, sel))])
    }
  }
  function onWheelStep(dir) {
    if (screenName === "now") nudgeVolume(dir)
    else moveSelection(dir)
  }
  function onMouseWheel(delta) {
    if (screenName === "now") nudgeVolume(delta)
    else moveSelection(-delta)
  }

  onTitleChanged: {
    scrubbing = false
    noteTrack()
  }
  onPlayerNameChanged: noteTrack()
  onCurrentItemsChanged: {
    if (sel >= currentItems.length) sel = Math.max(0, currentItems.length - 1)
    clampScroll()
  }
  onPopupOpenChanged: {
    if (bar && popupOpen) {
      if (bar.activePopout && bar.activePopout !== root) {
        if (typeof bar.activePopout.close === "function") bar.activePopout.close()
        bar.releasePopout(bar.activePopout)
      }
    }
    if (popupOpen) {
      scrubbing = false
      syncPlayhead()
      refreshArt()
    } else {
      scrubbing = false
    }
  }
  onSafeArtChanged: {
    if (SafeText.artAllowed(safeArt, remoteArtwork)) {
      artDrop.stop()
      refreshArt()
    } else {
      displayArt = ""
      artSource = ""
      if (artLive) artDrop.restart()
    }
  }
  onRemoteArtworkChanged: refreshArt()
  onDynamicColorChanged: {
    if (dynamicColor) refreshShellColor()
  }
  onPlaceScreenChanged: applySavedPlace()
  onTooltipTextChanged: {
    if (barHover.containsMouse && root.bar) root.bar.showTooltip(root, root.tooltipText)
  }
  Component.onCompleted: refreshArt()

  function refreshArt() {
    var art = safeArt
    if (!SafeText.artAllowed(art, remoteArtwork) || artScript === "") {
      displayArt = ""
      artSource = ""
      return
    }
    if (art === artSource && displayArt !== "") {
      refreshShellColor()
      return
    }
    var localPath = SafeText.artPath(art)
    var remoteUrl = localPath === "" ? SafeText.remoteArtUrl(art) : ""
    var dest = artCacheDir + "/" + SafeText.artCacheKey(art) + ".png"
    if (localPath !== "") artProc.command = ["bash", artScript, "local", localPath, dest]
    else if (remoteUrl !== "") artProc.command = ["bash", artScript, "remote", remoteUrl, dest]
    else return
    if (artProc.running) {
      artPending = true
      return
    }
    artProc.running = true
  }

  function refreshShellColor() {
    if (!dynamicColor) return
    var localPath = SafeText.artPath(displayArt)
    if (localPath === "" || (displayArt === sampledPath && artLive)) return
    colorProc.command = ["magick", "-limit", "memory", "32MiB", "-limit", "area", "1MP", localPath, "-colorspace", "sRGB", "-alpha", "off", "-sample", "16x16!", "txt:-"]
    if (colorProc.running) {
      colorPending = true
      return
    }
    colorProc.running = true
  }

  function applyShellSample(output) {
    var pixels = SafeText.magickPixels(output)
    if (!pixels) return false
    sampledPath = displayArt
    var count = Math.floor(pixels.length / 4)
    var side = Math.max(1, Math.round(Math.sqrt(count)))
    var rgb = Color.sampleGrid(pixels, side, side)
    var an = Color.anodize(rgb[0], rgb[1], rgb[2])
    sampledColor = Qt.rgba(an[0], an[1], an[2], 1)
    artPalette = Color.samplePalette(pixels, side, side)
    artLive = true
    return true
  }

  Process {
    id: artProc
    running: false
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var path = String(text || "").trim()
        if (path !== "" && SafeText.artPath("file://" + path) === path) {
          root.artSource = root.safeArt
          root.displayArt = "file://" + path
          root.refreshShellColor()
        } else if (root.artLive && root.artSource !== root.safeArt) {
          artDrop.restart()
        }
        if (root.artPending) {
          root.artPending = false
          root.refreshArt()
        }
      }
    }
  }

  Process {
    id: stateProc
    running: false
    stdinEnabled: true
    onStarted: {
      var body = root.statePayload
      write(root.utf8ByteLength(body) + "\n" + body)
      root.statePayload = ""
    }
    onExited: root.flushPrivateState()
  }

  Process {
    id: historyInit
    running: true
    command: ["bash", "-c",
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
      "clickwheel-private", root.historyPath, root.noticePath]
    onExited: {
      root.historyReady = true
      root.noticeReady = true
      historyFile.reload()
      noticeFile.reload()
    }
  }

  Process {
    id: colorProc
    running: false
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var ok = root.applyShellSample(text)
        if (!ok && root.artLive && root.sampledPath !== root.displayArt) artDrop.restart()
        if (root.colorPending) {
          root.colorPending = false
          root.refreshShellColor()
        }
      }
    }
  }

  PwObjectTracker { objects: sink ? [sink] : [] }

  // The shell exposes the theme's accent but not its magenta and cyan.
  FileView {
    id: themeFile
    path: Commons.Color.currentThemePath + "/colors.toml"
    watchChanges: false
    printErrors: false
    onLoaded: root.themeToml = text()
    onLoadFailed: root.themeToml = ""
  }
  Connections {
    target: Commons.Color
    function onAccentChanged() { themeFile.reload() }
    function onBackgroundChanged() { themeFile.reload() }
    function onForegroundChanged() { themeFile.reload() }
  }

  FileView {
    id: historyFile
    path: root.historyReady ? root.historyPath : ""
    atomicWrites: true
    watchChanges: false
    printErrors: false
    onLoaded: {
      root.recent = SafeText.parseRecent(text)
      root.noteTrack()
    }
    onLoadFailed: root.historyReady = true
  }

  FileView {
    id: noticeFile
    path: root.noticeReady ? root.noticePath : ""
    atomicWrites: true
    watchChanges: false
    printErrors: false
    onLoaded: root.remoteNoticeSeen = String(text || "").indexOf("\"seen\":true") !== -1 || String(text || "").indexOf("\"seen\": true") !== -1
  }

  FileView {
    id: placeFile
    path: root.placePath
    atomicWrites: true
    watchChanges: true
    printErrors: false
    onLoaded: {
      root.placeText = text()
      if (!root.moving) root.applySavedPlace()
    }
    onFileChanged: reload()
  }

  Timer {
    interval: 500
    repeat: true
    running: root.popupOpen && root.player && root.player.isPlaying
    onTriggered: root.tick = root.tick + 1
  }
  Timer {
    id: idleTimer
    interval: 8000
    repeat: false
    running: root.popupOpen && root.screenName !== "now"
    onTriggered: root.goNow()
  }
  Timer {
    id: volumeTimer
    interval: 2000
    repeat: false
    onTriggered: root.showingVolume = false
  }
  Timer {
    id: artDrop
    interval: 3000
    repeat: false
    onTriggered: if (!SafeText.artAllowed(root.safeArt, root.remoteArtwork)) root.artLive = false
  }

  Connections {
    target: root.bar
    enabled: root.bar !== null
    function onActivePopoutChanged() {
      if (root.alwaysOnTop) return
      if (root.popupOpen && root.bar.activePopout && root.bar.activePopout !== root) root.close()
    }
  }

  Connections {
    target: root.player
    enabled: root.player !== null
    function onPositionChanged() { root.syncPlayhead() }
    function onIsPlayingChanged() { root.syncPlayhead() }
  }

  Behavior on shellColor {
    ColorAnimation { duration: Style.duration(550); easing.type: Easing.OutCubic }
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Timer {
    id: ipcPressTimer
    interval: 140
    onTriggered: clickWheel.markHeld("")
  }

  ShellIpc {
    target: "io.github.rystedtcreative.clickwheel"
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function press(zone: string): void {
      if (zone !== "menu" && zone !== "play" && zone !== "prev" && zone !== "next" && zone !== "center") return
      if (!root.popupOpen) root.open()
      clickWheel.markHeld(zone)
      ipcPressTimer.restart()
      root.onWheelZone(zone)
    }
    function step(direction: int): void {
      var dir = direction > 0 ? 1 : (direction < 0 ? -1 : 0)
      if (dir === 0) return
      if (!root.popupOpen) root.open()
      root.onWheelStep(dir)
    }
  }

  component PlaceDragArea: MouseArea {
    id: drag
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    preventStealing: true
    cursorShape: root.moving ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    onPressed: function(mouse) { root.beginPlaceDrag(drag, mouse) }
    onPositionChanged: function(mouse) { root.updatePlaceDrag(drag, mouse) }
    onReleased: root.endPlaceDrag()
    onCanceled: root.endPlaceDrag()
  }

  Item {
    id: button
    anchors.fill: parent

    readonly property bool showPill: !root.vertical && root.barTitle !== ""
    readonly property int barFontPx: root.bar && root.bar.fontSize ? root.bar.fontSize : Style.font.bodySmall
    readonly property color barFg: root.bar ? root.bar.barForeground : Commons.Color.foreground
    readonly property color pillInk: Color.ink(root.shellColor.r, root.shellColor.g, root.shellColor.b)
    readonly property real targetPillAlpha: {
      if (!showPill && !(root.vertical && root.hasTrack)) return 0
      if (root.popupOpen) return root.isPlaying ? 0.96 : 0.78
      var base = root.isPlaying ? 0.68 : 0.42
      return barHover.containsMouse ? Math.min(0.82, base + 0.12) : base
    }
    property real pillAlpha: targetPillAlpha
    Behavior on pillAlpha {
      NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
    }

    implicitWidth: root.vertical
      ? root.barSize
      : (showPill ? pill.width + Style.space(6) : Math.max(idleGlyph.implicitWidth + Style.space(12), root.barSize))
    implicitHeight: root.vertical
      ? Math.max(idleGlyph.implicitHeight + Style.space(10), root.barSize)
      : root.barSize

    Rectangle {
      id: pill
      visible: button.showPill || (root.vertical && root.hasTrack)
      anchors.centerIn: parent
      width: button.showPill
        ? pillRow.implicitWidth + Style.space(18)
        : Math.max(idleGlyph.implicitWidth + Style.space(8), root.barSize - Style.space(6))
      height: button.showPill
        ? Math.min(root.barSize - Style.space(4), Math.max(pillRow.implicitHeight + Style.space(6), root.barSize - Style.space(6)))
        : Math.max(idleGlyph.implicitHeight + Style.space(8), root.barSize - Style.space(6))
      radius: Math.min(width, height) / 2
      color: Qt.rgba(root.shellColor.r, root.shellColor.g, root.shellColor.b, button.pillAlpha)
      border.width: 1
      border.color: Qt.rgba(1, 1, 1, root.isPlaying ? 0.16 : 0.10)

      Row {
        id: pillRow
        visible: button.showPill
        anchors.centerIn: parent
        spacing: Style.space(6)

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: root.isPlaying ? "\u{F075A}" : "\u{F03E4}"
          color: button.pillInk
          opacity: root.isPlaying ? 1.0 : 0.78
          font.family: root.iconFont
          font.pixelSize: button.barFontPx
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: SafeText.barClip(root.barTitle, 32)
          color: button.pillInk
          opacity: root.isPlaying ? 1.0 : 0.78
          font.family: root.iconFont
          font.pixelSize: button.barFontPx
        }
      }
    }

    Text {
      id: idleGlyph
      visible: !button.showPill
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: (root.hasTrack && !root.isPlaying) ? "\u{F03E4}" : "\u{F075A}"
      color: (root.vertical && root.hasTrack) ? button.pillInk : button.barFg
      opacity: root.isPlaying ? 1.0 : (barHover.containsMouse ? 0.85 : 0.55)
      font.family: root.iconFont
      font.pixelSize: button.barFontPx
    }

    MouseArea {
      id: barHover
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      cursorShape: Qt.PointingHandCursor
      onClicked: function(mouse) {
        if (mouse.button === Qt.RightButton) root.togglePlay()
        else if (mouse.button === Qt.MiddleButton) root.goNext()
        else root.toggle()
      }
      onWheel: function(wheel) {
        if (wheel.angleDelta.y > 0) root.goPrevious()
        else if (wheel.angleDelta.y < 0) root.goNext()
        wheel.accepted = true
      }
      onEntered: if (root.bar) root.bar.showTooltip(root, root.tooltipText)
      onExited: if (root.bar) root.bar.hideTooltip(root)
    }
  }

  // A screen-sized layer, not a popup. A mapped popup ignores position
  // changes, so a drag only showed up the next time it opened. The iPod's
  // x and y live in this window, and a drag updates them directly.
  PanelWindow {
    id: popup

    readonly property var anchorWindow: button ? button.QsWindow.window : null
    readonly property int shadowPadX: Math.round(root.ps(26))
    readonly property int shadowPadTop: Math.round(root.ps(14))
    readonly property int shadowPadBottom: Math.round(root.ps(34))
    readonly property int ipodW: Math.round(root.ps(254))
    readonly property int ipodH: Math.round(root.ps(438))
    readonly property real ipodRadius: Math.round(root.ps(24))
    readonly property int edgeMargin: Style.gapsOut
    property real bodyX: 0
    property real bodyY: 0

    screen: anchorWindow ? anchorWindow.screen : null
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "clickwheel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    visible: root.popupOpen || pocketRig.opacity > 0
    color: "transparent"

    // Hold the entrance until the compositor has mapped the surface, or the
    // first frames of the slide play while the window is still invisible
    // and the iPod pops in half-faded.
    property bool revealed: false
    readonly property bool surfaceReady: root.popupOpen && backingWindowVisible && width > 1 && height > 1
    // Hyprland puts the first frame on screen a few frames after Qt reports
    // the window mapped; a short settle keeps the start of the slide visible.
    onSurfaceReadyChanged: {
      if (surfaceReady && !root.moving) root.settlePlace()
      if (!surfaceReady) revealTimer.stop()
      else if (!revealed) revealTimer.restart()
    }
    onVisibleChanged: if (!visible) revealed = false
    Timer {
      id: revealTimer
      interval: 50
      repeat: false
      onTriggered: if (popup.surfaceReady) popup.revealed = true
    }
    // While dragging, the whole screen keeps the pointer so the iPod can
    // cross the spot the mask was a frame ago. Otherwise only the body takes clicks.
    mask: Region { item: root.moving ? popup.contentItem : (root.popupOpen ? clickArea : null) }

    // Where ClickWheel comes to rest. The mask doesn't notice its item being moved
    // or scaled by a parent, so following the body itself would leave the mask
    // where the slide began, with the bottom of the wheel dead to clicks.
    Item {
      id: clickArea
      x: popup.bodyX
      y: popup.bodyY
      width: popup.ipodW
      height: popup.ipodH
    }

    HyprlandFocusGrab {
      active: root.popupOpen && !root.alwaysOnTop
      windows: popup.anchorWindow ? [popup, popup.anchorWindow] : [popup]
      onCleared: if (!root.alwaysOnTop) root.close()
    }

    Item {
      id: pocketRig
      x: popup.bodyX - popup.shadowPadX + (root.bar && root.bar.position === "left" ? -slideDist : root.bar && root.bar.position === "right" ? slideDist : 0)
      y: popup.bodyY - popup.shadowPadTop + (!root.bar || root.bar.position === "top" ? -slideDist : root.bar.position === "bottom" ? slideDist : 0)
      width: popup.ipodW + popup.shadowPadX * 2
      height: popup.ipodH + popup.shadowPadTop + popup.shadowPadBottom

      // Pulls smoothly out of your virtual pocket from the bar edge.
      // In: slides out from under the bar, fades up, and settles to full size.
      // Out: slips back toward the bar, quicker than it came.
      property real shown: root.popupOpen && popup.revealed ? 1 : 0
      Behavior on shown {
        id: showing
        NumberAnimation {
          duration: Style.duration(showing.targetValue > 0 ? 260 : 150)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }
      opacity: Math.min(1, shown * 1.6)
      scale: 0.96 + 0.04 * shown
      transformOrigin: !root.bar || root.bar.position === "top" ? Item.Top
        : root.bar.position === "bottom" ? Item.Bottom
        : root.bar.position === "left" ? Item.Left : Item.Right
      readonly property real slideDist: root.ps(28) * (1 - shown)

      // Offscreen silhouette for the soft physical drop shadow.
      Rectangle {
        id: shadowCaster
        x: popup.shadowPadX
        y: popup.shadowPadTop
        width: popup.ipodW
        height: popup.ipodH
        radius: popup.ipodRadius
        color: "#000000"
        visible: false
      }

      MultiEffect {
        source: shadowCaster
        anchors.fill: shadowCaster
        autoPaddingEnabled: true
        shadowEnabled: true
        shadowColor: "#c8000000"
        shadowBlur: 0.92
        shadowHorizontalOffset: 0
        shadowVerticalOffset: root.ps(10)
        shadowScale: 1.0
      }

      Item {
        id: ipodBody
        x: popup.shadowPadX
        y: popup.shadowPadTop
        width: popup.ipodW
        height: popup.ipodH
        // The wheel's previous and next stay on the left and right, as on the device.
        LayoutMirroring.enabled: false
        LayoutMirroring.childrenInherit: true

        // Anodized aluminum base.
        Rectangle {
          anchors.fill: parent
          radius: popup.ipodRadius
          color: root.shellColor
        }

        // Top-to-bottom soft metallic shading.
        Rectangle {
          anchors.fill: parent
          radius: popup.ipodRadius
          gradient: Gradient {
            GradientStop { position: 0.0; color: "#30ffffff" }
            GradientStop { position: 0.34; color: "#05ffffff" }
            GradientStop { position: 0.72; color: "#00000000" }
            GradientStop { position: 1.0; color: "#42000000" }
          }
        }

        // Curved brushed-aluminum horizontal sheen.
        Rectangle {
          anchors.fill: parent
          radius: popup.ipodRadius
          gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "#26000000" }
            GradientStop { position: 0.12; color: "#04ffffff" }
            GradientStop { position: 0.34; color: "#20ffffff" }
            GradientStop { position: 0.54; color: "#06ffffff" }
            GradientStop { position: 0.88; color: "#00000000" }
            GradientStop { position: 1.0; color: "#2a000000" }
          }
        }

        // Inner specular chamfer highlight.
        Rectangle {
          anchors.fill: parent
          anchors.margins: 1
          radius: popup.ipodRadius - 1
          color: "transparent"
          border.color: "#36ffffff"
          border.width: 1
        }

        // Outer dark hairline edge for physical definition.
        Rectangle {
          anchors.fill: parent
          radius: popup.ipodRadius
          color: "transparent"
          border.color: "#52000000"
          border.width: 1
        }

        // Recessed screen housing.
        Item {
          id: screenBox
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.leftMargin: root.ps(16)
          anchors.rightMargin: root.ps(16)
          anchors.topMargin: root.ps(16)
          height: Math.round(ipodBody.height * 0.48)

          // Subtle machined lip around the screen cutout.
          Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            radius: root.ps(10)
            color: "transparent"
            border.color: "#28ffffff"
            border.width: 1
          }

          Rectangle {
            anchors.fill: parent
            radius: root.ps(9)
            color: "#090a0d"
            border.color: "#44000000"
            border.width: 1

            // Rounded alpha mask so the title bar, art, and menu rows clip cleanly inside the bezel.
            Rectangle {
              id: lcdMask
              anchors.fill: lcdContent
              radius: root.ps(6)
              color: "#ffffff"
              visible: false
              layer.enabled: true
            }

            Item {
              id: lcdContent
              anchors.fill: parent
              anchors.margins: root.ps(3)
              layer.enabled: true
              layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: lcdMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
              }

              Rectangle {
                anchors.fill: parent
                color: root.screenName === "now" ? "#111318" : "#ffffff"
              }

              Image {
                anchors.fill: parent
                visible: root.screenName === "now" && root.displayArt !== ""
                // Keep the art loaded while the iPod is put away, so the
                // screen isn't black for the first frames of the slide-out.
                source: root.displayArt
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                sourceSize.width: 512
                sourceSize.height: 512
              }

              Rectangle {
                visible: root.showRemoteNotice
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: statusBar.height
                anchors.margins: root.ps(8)
                height: remoteNoticeCol.implicitHeight + root.ps(12)
                radius: root.ps(6)
                color: "#e6121418"
                z: 20
                Column {
                  id: remoteNoticeCol
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.margins: root.ps(8)
                  spacing: root.ps(3)
                  Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    text: strings.t("notice.remote.title")
                    color: "#ffffff"
                    font.family: root.ipodFont
                    font.pixelSize: root.fontPx(Style.font.caption)
                    font.bold: true
                    wrapMode: Text.WordWrap
                  }
                  Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    text: strings.t("notice.remote.body")
                    color: "#d9ffffff"
                    font.family: root.ipodFont
                    font.pixelSize: root.fontPx(Style.font.caption)
                    wrapMode: Text.WordWrap
                  }
                }
              }

              // Classic silver iPod status bar.
              Rectangle {
                id: statusBar
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: root.ps(22)
                z: 10
                gradient: Gradient {
                  GradientStop { position: 0.0; color: "#f7f8fa" }
                  GradientStop { position: 0.52; color: "#dfe2e7" }
                  GradientStop { position: 1.0; color: "#c5c9d1" }
                }

                Rectangle {
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.bottom: parent.bottom
                  height: 1
                  color: "#9ca1ab"
                }

                Text {
                  id: playMark
                  anchors.left: parent.left
                  anchors.leftMargin: root.ps(7)
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: root.isPlaying ? "\u{F040A}" : "\u{F03E4}"
                  color: root.isPlaying ? "#2463cc" : "#525660"
                  font.family: root.iconFont
                  font.pixelSize: root.fontPx(Style.font.caption)
                }
                Text {
                  anchors.left: playMark.right
                  anchors.right: batteryMark.left
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.leftMargin: root.ps(4)
                  anchors.rightMargin: root.ps(4)
                  textFormat: Text.PlainText
                  text: root.screenTitle
                  color: "#1a1c20"
                  font.family: root.ipodFont
                  font.pixelSize: root.fontPx(Style.font.caption)
                  font.bold: true
                  horizontalAlignment: Text.AlignHCenter
                  elide: Text.ElideRight
                }
                Item {
                  id: batteryMark
                  anchors.right: parent.right
                  anchors.rightMargin: root.ps(7)
                  anchors.verticalCenter: parent.verticalCenter
                  width: root.batteryPresent ? root.ps(18) : playMark.implicitWidth
                  height: root.ps(10)

                  Rectangle {
                    visible: root.batteryPresent
                    anchors.fill: parent
                    anchors.rightMargin: root.ps(2)
                    color: "#22ffffff"
                    border.color: "#4a4e57"
                    border.width: 1
                    radius: 1.5
                  }
                  Rectangle {
                    visible: root.batteryPresent
                    width: root.ps(2)
                    height: parent.height * 0.45
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 0.5
                    color: "#4a4e57"
                  }
                  Rectangle {
                    visible: root.batteryPresent
                    x: 2
                    y: 2
                    width: Math.max(0, (parent.width - root.ps(2) - 4) * root.batteryLevel)
                    height: parent.height - 4
                    radius: 1
                    color: root.batteryLevel < 0.2 ? "#d94a3d" : "#37b24d"
                  }
                }
              }

              MouseArea {
                anchors.fill: parent
                enabled: root.screenName === "now"
                cursorShape: root.player ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.raisePlayer()
              }

              // The silver status bar is the drag handle. It sits above the
              // screen click so a press here moves the iPod instead of the player.
              PlaceDragArea {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: statusBar.height
                z: 40
              }

              // Now Playing bottom scrim + metadata + progress / volume.
              Item {
                visible: root.screenName === "now"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: nowText.implicitHeight + root.ps(20)

                Rectangle {
                  anchors.fill: parent
                  gradient: Gradient {
                    GradientStop { position: 0.0; color: "#00000000" }
                    GradientStop { position: 0.32; color: "#99000000" }
                    GradientStop { position: 1.0; color: "#e0000000" }
                  }
                }

                Column {
                  id: nowText
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.bottom: parent.bottom
                  anchors.margins: root.ps(9)
                  spacing: root.ps(3)

                  Text {
                    width: parent.width
                    visible: !root.hasTrack
                    textFormat: Text.PlainText
                    text: strings.t("empty.nothing")
                    color: "#ffffff"
                    font.family: root.ipodFont
                    font.pixelSize: root.fontPx(Style.font.body)
                    font.bold: true
                    elide: Text.ElideRight
                  }
                  Text {
                    id: emptyHint
                    width: parent.width
                    visible: !root.hasTrack
                    opacity: root.showingVolume ? 0 : 1
                    textFormat: Text.PlainText
                    text: strings.t("empty.hint")
                    color: "#bfffffff"
                    font.family: root.ipodFont
                    font.pixelSize: root.fontPx(Style.font.caption)
                    elide: Text.ElideRight
                  }
                  Text {
                    width: parent.width
                    visible: root.hasTrack
                    textFormat: Text.PlainText
                    text: root.title
                    color: "#ffffff"
                    font.family: root.ipodFont
                    font.pixelSize: root.fontPx(Style.font.body)
                    font.bold: true
                    elide: Text.ElideRight
                  }
                  Text {
                    width: parent.width
                    visible: root.hasTrack && (root.artist !== "" || root.album !== "")
                    textFormat: Text.PlainText
                    text: root.artist !== "" ? root.artist : root.album
                    color: "#c8ffffff"
                    font.family: root.ipodFont
                    font.pixelSize: root.fontPx(Style.font.caption)
                    elide: Text.ElideRight
                  }

                  // Scrubbable progress bar.
                  Item {
                    id: progressWrap
                    width: parent.width
                    height: root.ps(8) + trackFill.headroom
                    // The bar's middle. Blocks stand above it, so it sits low.
                    readonly property real axis: height - root.ps(8) / 2
                    visible: root.hasTrack && root.trackLength > 0
                    opacity: root.showingVolume ? 0 : 1

                    Rectangle {
                      id: progressTrack
                      anchors.left: parent.left
                      anchors.right: parent.right
                      y: Math.round(progressWrap.axis - height / 2)
                      height: root.ps(4)
                      radius: height / 2
                      color: "#44ffffff"

                      TrackFill {
                        id: trackFill
                        anchors.fill: parent
                        mode: root.visualizer
                        zoom: root.zoom
                        fraction: root.trackLength > 0 ? root.displayPos / root.trackLength : 0
                        playing: root.isPlaying
                        shown: root.popupOpen && root.screenName === "now" && progressWrap.visible
                        node: root.sink
                        toneA: Qt.rgba(root.palette[0][0], root.palette[0][1], root.palette[0][2], 1)
                        toneB: Qt.rgba(root.palette[1][0], root.palette[1][1], root.palette[1][2], 1)
                        toneC: Qt.rgba(root.palette[2][0], root.palette[2][1], root.palette[2][2], 1)
                        Behavior on toneA { ColorAnimation { duration: Style.duration(550); easing.type: Easing.OutCubic } }
                        Behavior on toneB { ColorAnimation { duration: Style.duration(550); easing.type: Easing.OutCubic } }
                        Behavior on toneC { ColorAnimation { duration: Style.duration(550); easing.type: Easing.OutCubic } }
                      }
                    }

                    Rectangle {
                      visible: root.canSeek
                      width: (seekArea.containsMouse || root.scrubbing) ? root.ps(8) : root.ps(6)
                      height: width
                      radius: width / 2
                      color: "#ffffff"
                      y: Math.round(progressWrap.axis - height / 2)
                      x: Math.max(0, Math.min(parent.width - width, parent.width * (root.displayPos / root.trackLength) - width / 2))
                      Behavior on width { NumberAnimation { duration: Style.duration(120) } }
                    }

                    MouseArea {
                      id: seekArea
                      anchors.fill: parent
                      anchors.topMargin: -root.ps(6)
                      anchors.bottomMargin: -root.ps(6)
                      hoverEnabled: true
                      enabled: root.canSeek && !root.showingVolume
                      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                      onPressed: function(mouse) {
                        root.scrubbing = true
                        root.scrubFraction = Math.max(0, Math.min(1, mouse.x / width))
                      }
                      onPositionChanged: function(mouse) {
                        if (mouse.buttons & Qt.LeftButton) {
                          root.scrubFraction = Math.max(0, Math.min(1, mouse.x / width))
                        }
                      }
                      onReleased: function(mouse) {
                        var frac = Math.max(0, Math.min(1, mouse.x / width))
                        root.scrubbing = false
                        root.seekTo(frac)
                      }
                      onCanceled: root.scrubbing = false
                    }
                  }

                  Item {
                    id: timeRow
                    width: parent.width
                    height: elapsed.implicitHeight
                    visible: root.hasTrack
                    // Without a progress bar, the volume takes this line.
                    opacity: root.showingVolume && !progressWrap.visible ? 0 : 1
                    Text {
                      id: elapsed
                      anchors.left: parent.left
                      textFormat: Text.PlainText
                      text: SafeText.clock(root.displayPos)
                      color: "#c8ffffff"
                      font.family: root.ipodFont
                      font.pixelSize: root.fontPx(Style.font.caption)
                    }
                    Text {
                      anchors.right: parent.right
                      visible: root.trackLength > 0
                      textFormat: Text.PlainText
                      text: "-" + SafeText.clock(Math.max(0, root.trackLength - root.displayPos))
                      color: "#c8ffffff"
                      font.family: root.ipodFont
                      font.pixelSize: root.fontPx(Style.font.caption)
                    }
                  }
                }

                // Volume (shows whenever the wheel adjusts it). Laid over the progress
                // bar, outside the column, so the text above never moves.
                Row {
                  anchors.left: nowText.left
                  anchors.right: nowText.right
                  y: {
                    var line = root.hasTrack ? timeRow : emptyHint
                    var middle = progressWrap.visible ? progressWrap.y + progressWrap.axis : line.y + line.height / 2
                    return Math.round(nowText.y + middle - height / 2)
                  }
                  spacing: root.ps(6)
                  visible: root.showingVolume
                  Text {
                    id: volIcon
                    textFormat: Text.PlainText
                    text: root.volumeGlyph
                    color: "#ffffff"
                    font.pixelSize: root.fontPx(Style.font.caption)
                    font.family: root.iconFont
                    anchors.verticalCenter: parent.verticalCenter
                  }
                  Rectangle {
                    width: Math.max(20, parent.width - volIcon.implicitWidth - volPct.implicitWidth - root.ps(12))
                    height: root.ps(5)
                    radius: height / 2
                    color: "#44ffffff"
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                      width: parent.width * root.outputLevel
                      height: parent.height
                      radius: height / 2
                      color: "#ffffff"
                    }
                  }
                  Text {
                    id: volPct
                    textFormat: Text.PlainText
                    text: Math.round(root.outputLevel * 100) + "%"
                    color: "#d9ffffff"
                    font.family: root.ipodFont
                    font.pixelSize: root.fontPx(Style.font.caption)
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }
              }

              // Classic iPod menu list view.
              Item {
                id: menuArea
                visible: root.screenName !== "now"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: statusBar.bottom
                anchors.bottom: parent.bottom

                WheelHandler {
                  enabled: root.screenName !== "now"
                  onWheel: function(event) {
                    var dy = event.angleDelta.y
                    if (dy === 0) return
                    root.menuWheelAccum += dy
                    while (root.menuWheelAccum >= 120) {
                      root.menuWheelAccum -= 120
                      root.moveSelection(-1)
                    }
                    while (root.menuWheelAccum <= -120) {
                      root.menuWheelAccum += 120
                      root.moveSelection(1)
                    }
                    event.accepted = true
                  }
                }

                Column {
                  id: menuColumn
                  anchors.left: parent.left
                  anchors.right: scroll.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom

                  Repeater {
                    model: root.shownItems
                    delegate: Rectangle {
                      required property var modelData
                      required property int index
                      readonly property bool here: root.topIndex + index === root.sel
                      width: menuColumn.width
                      height: root.rowH
                      color: here ? Commons.Color.accent : "#ffffff"

                      // Subtle retro glossy sheen on the highlighted iPod menu row.
                      Rectangle {
                        anchors.fill: parent
                        visible: parent.here
                        gradient: Gradient {
                          GradientStop { position: 0.0; color: "#32ffffff" }
                          GradientStop { position: 0.5; color: "#00ffffff" }
                          GradientStop { position: 1.0; color: "#28000000" }
                        }
                      }

                      Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1
                        visible: !parent.here
                        color: "#eef0f4"
                      }

                      Text {
                        id: rowLabel
                        anchors.left: parent.left
                        anchors.leftMargin: root.ps(8)
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - root.ps(14) - (rowSub.visible ? rowSub.width + root.ps(6) : 0) - (rowChevron.visible ? root.ps(12) : 0)
                        textFormat: Text.PlainText
                        text: SafeText.plain(modelData.label, 160)
                        color: parent.here ? root.menuInk : (modelData.kind === "none" ? "#8a8d94" : "#1a1c20")
                        font.family: modelData.fontFamily ? modelData.fontFamily : root.ipodFont
                        font.pixelSize: root.fontPx(Style.font.caption)
                        font.bold: parent.here
                        elide: Text.ElideRight
                      }
                      Text {
                        id: rowSub
                        anchors.right: rowChevron.visible ? rowChevron.left : parent.right
                        anchors.rightMargin: root.ps(5)
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width * 0.42)
                        visible: text !== ""
                        textFormat: Text.PlainText
                        text: modelData.sub ? SafeText.plain(modelData.sub, 48) : ""
                        color: parent.here ? root.menuInk : "#7a7d84"
                        font.family: root.ipodFont
                        font.pixelSize: root.fontPx(Style.font.caption)
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignRight
                      }
                      Text {
                        id: rowChevron
                        anchors.right: parent.right
                        anchors.rightMargin: root.ps(6)
                        anchors.verticalCenter: parent.verticalCenter
                        visible: modelData.kind === "open" || modelData.kind === "output"
                        textFormat: Text.PlainText
                        text: "›"
                        color: parent.here ? root.menuInk : "#8a8d94"
                        font.family: root.ipodFont
                        font.pixelSize: root.fontPx(Style.font.body)
                        font.bold: true
                      }
                      MouseArea {
                        anchors.fill: parent
                        enabled: modelData.kind !== "none"
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                          root.sel = root.topIndex + index
                          root.activate(modelData)
                        }
                      }
                    }
                  }
                }

                Rectangle {
                  id: scroll
                  anchors.right: parent.right
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  width: root.currentItems.length > root.menuRows ? root.ps(6) : 0
                  color: "#e6e8ec"
                  visible: width > 0
                  Rectangle {
                    width: parent.width - 2
                    x: 1
                    radius: 2
                    color: Commons.Color.accent
                    height: Math.max(root.ps(12), parent.height * root.menuRows / Math.max(1, root.currentItems.length))
                    y: (parent.height - height) * root.topIndex / Math.max(1, root.currentItems.length - root.menuRows)
                  }
                }
              }

              // Very subtle glass sheen over the top of the recessed LCD.
              Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: parent.height * 0.28
                z: 50
                gradient: Gradient {
                  GradientStop { position: 0.0; color: "#14ffffff" }
                  GradientStop { position: 1.0; color: "#00ffffff" }
                }
              }
            }
          }
        }

        // Click wheel centered in the lower aluminum deck.
        Item {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: screenBox.bottom
          anchors.bottom: parent.bottom

          PlaceDragArea { anchors.fill: parent }

          Wheel {
            id: clickWheel
            anchors.centerIn: parent
            diameter: Math.max(root.ps(112), Math.min(parent.width - root.ps(42), parent.height - root.ps(26)))
            fontFamily: root.ipodFont
            shellColor: root.shellColor
            onClickedZone: function(zone) { root.onWheelZone(zone) }
            onStepped: function(direction) { root.onWheelStep(direction) }
            onWheelScrolled: function(delta) { root.onMouseWheel(delta) }
          }
        }

        // Metal frame. The screen is inset by the same amount, so these
        // strips sit on aluminum and leave the screen and wheel alone.
        PlaceDragArea {
          anchors.left: parent.left
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          width: root.ps(16)
          z: 6
        }
        PlaceDragArea {
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          width: root.ps(16)
          z: 6
        }
        PlaceDragArea {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          height: root.ps(16)
          z: 6
        }

        // The four corners resize it, with the opposite corner held still.
        Repeater {
          model: [[-1, -1], [1, -1], [-1, 1], [1, 1]]
          MouseArea {
            id: grip
            required property var modelData
            readonly property int cx: modelData[0]
            readonly property int cy: modelData[1]
            x: cx < 0 ? 0 : parent.width - width
            y: cy < 0 ? 0 : parent.height - height
            width: root.ps(20)
            height: width
            z: 7
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            preventStealing: true
            cursorShape: cx === cy ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
            onPressed: function(mouse) { root.beginPlaceDrag(grip, mouse) }
            onPositionChanged: function(mouse) { root.updateResize(grip, mouse, cx, cy) }
            onReleased: root.endResize(cx, cy)
            onCanceled: root.endResize(cx, cy)
            onDoubleClicked: root.resetSize(cx, cy)
          }
        }
      }
    }
  }
}
