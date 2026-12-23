import QtQuick
import QtQuick.Window

// The click wheel. A tap on a quadrant or the center reports that zone.
// A circular drag or mouse wheel scroll reports clockwise (+1) or
// counterclockwise (-1) in 15 degree steps, the same step the phone widget uses.
Item {
  id: root

  property real diameter: 160
  property string fontFamily: "Adwaita Sans"
  property string held: ""
  property color shellColor: "#4a4d55"

  signal clickedZone(string zone)
  signal stepped(int direction)
  signal wheelScrolled(int delta)

  implicitWidth: diameter
  implicitHeight: diameter

  property real turn: 0
  property real wheelAccum: 0
  property real lastX: 0
  property real lastY: 0
  property string pressZone: ""
  property bool dragged: false

  function zoneAt(x, y) {
    var px = x - width / 2
    var py = y - height / 2
    var pr = Math.sqrt(px * px + py * py)
    var outer = width / 2
    if (pr > outer) return ""
    if (pr < outer * 0.36) return "center"
    if (Math.abs(py) > Math.abs(px)) return py < 0 ? "menu" : "play"
    return px < 0 ? "prev" : "next"
  }

  function markHeld(zone) {
    if (held === zone) return
    held = zone
    face.requestPaint()
  }

  // Proportions measured from a photo of a 6th-generation iPod classic,
  // as fractions of the wheel radius r. Every legend is the same height,
  // a tenth of r, in mid-gray silk-screen at about 60% of the face's tone.
  readonly property real radius: width / 2 - 2
  readonly property real legendH: radius * 0.098
  readonly property real innerR: radius * 0.362
  readonly property color faceColor: "#eceded"
  readonly property color inkColor: "#7e8085"

  Canvas {
    id: face
    // Canvas paints at logical size and is then stretched on a fractional
    // scale display, which blurs the rims and icons. Paint at device pixels
    // and scale the item back down instead.
    readonly property real dpr: Math.max(1, Screen.devicePixelRatio)
    width: root.width * dpr
    height: root.height * dpr
    scale: 1 / dpr
    transformOrigin: Item.TopLeft
    onDprChanged: requestPaint()

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      ctx.scale(dpr, dpr)
      var c = root.width / 2
      var r = root.radius
      var inner = root.innerR
      var h = root.legendH
      ctx.clearRect(0, 0, root.width, root.height)

      // Thin shadow line where the wheel meets the shell.
      ctx.beginPath()
      ctx.fillStyle = "rgba(0,0,0,0.42)"
      ctx.arc(c, c, r + 1, 0, Math.PI * 2)
      ctx.fill()

      // Flat pearl face, the faintest top light.
      var disc = ctx.createLinearGradient(c, c - r, c, c + r)
      disc.addColorStop(0, Qt.lighter(root.faceColor, 1.02))
      disc.addColorStop(1, Qt.darker(root.faceColor, 1.035))
      ctx.beginPath()
      ctx.fillStyle = disc
      ctx.arc(c, c, r, 0, Math.PI * 2)
      ctx.fill()

      if (root.held === "menu") shade(ctx, c, r, -135)
      else if (root.held === "next") shade(ctx, c, r, -45)
      else if (root.held === "play") shade(ctx, c, r, 45)
      else if (root.held === "prev") shade(ctx, c, r, 135)

      // Bevel highlight just inside the rim.
      ctx.beginPath()
      ctx.strokeStyle = "rgba(255,255,255,0.75)"
      ctx.lineWidth = 1
      ctx.arc(c, c, r - 0.75, 0, Math.PI * 2)
      ctx.stroke()

      ctx.fillStyle = root.inkColor
      var reach = r * 0.793
      var tri = h * 0.76
      var bar = h * 0.27

      // |◀◀ previous
      var x0 = c - reach - h * 0.93
      ctx.fillRect(x0, c - h / 2, bar, h)
      triangle(ctx, x0 + bar + h * 0.1, c, tri, h, -1)
      triangle(ctx, x0 + bar + h * 0.1 + tri, c, tri, h, -1)

      // ▶▶| next
      var x1 = c + reach + h * 0.93
      ctx.fillRect(x1 - bar, c - h / 2, bar, h)
      triangle(ctx, x1 - bar - h * 0.1, c, tri, h, 1)
      triangle(ctx, x1 - bar - h * 0.1 - tri, c, tri, h, 1)

      // ▶❙❙ play / pause
      var py = c + r * 0.829
      var pw = h * 2.36
      var px = c - pw / 2
      triangle(ctx, px + h * 0.95, py, h * 0.95, h, 1)
      ctx.fillRect(px + h * 1.55, py - h / 2, bar, h)
      ctx.fillRect(px + h * 2.09, py - h / 2, bar, h)

      // Center button: the shell's own metal, set into the face.
      ctx.beginPath()
      ctx.strokeStyle = "rgba(255,255,255,0.8)"
      ctx.lineWidth = 1
      ctx.arc(c, c, inner + 1.25, 0, Math.PI * 2)
      ctx.stroke()

      ctx.beginPath()
      ctx.fillStyle = root.shellColor
      ctx.arc(c, c, inner, 0, Math.PI * 2)
      ctx.fill()

      var cap = ctx.createLinearGradient(c, c - inner, c, c + inner)
      if (root.held === "center") {
        cap.addColorStop(0, "rgba(0,0,0,0.22)")
        cap.addColorStop(1, "rgba(255,255,255,0.06)")
      } else {
        cap.addColorStop(0, "rgba(255,255,255,0.10)")
        cap.addColorStop(1, "rgba(0,0,0,0.06)")
      }
      ctx.beginPath()
      ctx.fillStyle = cap
      ctx.arc(c, c, inner, 0, Math.PI * 2)
      ctx.fill()

      ctx.beginPath()
      ctx.strokeStyle = "rgba(0,0,0,0.55)"
      ctx.lineWidth = 1.2
      ctx.arc(c, c, inner, 0, Math.PI * 2)
      ctx.stroke()
    }

    // A triangle whose base is at x and whose tip points dir (+1 right, -1 left).
    function triangle(ctx, tipX, cy, w, h, dir) {
      ctx.beginPath()
      ctx.moveTo(tipX, cy)
      ctx.lineTo(tipX - dir * w, cy - h / 2)
      ctx.lineTo(tipX - dir * w, cy + h / 2)
      ctx.closePath()
      ctx.fill()
    }

    function shade(ctx, c, r, startDeg) {
      var start = startDeg * Math.PI / 180
      var sweep = 90 * Math.PI / 180
      ctx.beginPath()
      ctx.moveTo(c, c)
      ctx.arc(c, c, r, start, start + sweep)
      ctx.closePath()
      ctx.fillStyle = "rgba(0,0,0,0.07)"
      ctx.fill()
    }

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
  }

  // MENU in silk-screen gray. Noto Sans Bold is the nearest installed cut
  // to the original's semibold Myriad, and at its own spacing it already
  // runs the original's width, about 3.9 times the legend height.
  Text {
    id: menuLabel
    text: "MENU"
    textFormat: Text.PlainText
    color: root.inkColor
    renderType: Text.NativeRendering
    font.family: "Noto Sans"
    font.weight: Font.Bold
    // Noto's capitals stand 0.714 em tall.
    font.pixelSize: Math.round(root.legendH / 0.714)
    font.hintingPreference: Font.PreferVerticalHinting
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.round(root.height / 2 - root.radius * 0.864 - height / 2)
  }

  onShellColorChanged: face.requestPaint()

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    preventStealing: true

    onPressed: function(mouse) {
      root.turn = 0
      root.dragged = false
      root.lastX = mouse.x
      root.lastY = mouse.y
      root.pressZone = root.zoneAt(mouse.x, mouse.y)
      root.markHeld(root.pressZone)
    }
    onReleased: {
      root.pressZone = ""
      root.markHeld("")
    }
    onCanceled: {
      root.pressZone = ""
      root.markHeld("")
    }
    onPositionChanged: function(mouse) {
      if (!(mouse.buttons & Qt.LeftButton)) return
      // Only the outer wheel ring tracks circular drag; the center button stays a crisp click.
      if (root.pressZone === "" || root.pressZone === "center") return
      var dx = mouse.x - root.lastX
      var dy = mouse.y - root.lastY
      root.lastX = mouse.x
      root.lastY = mouse.y
      if (!root.dragged) {
        if (dx * dx + dy * dy < 16) return
        root.dragged = true
        root.markHeld("")
      }
      var gx = mouse.x - root.width / 2
      var gy = mouse.y - root.height / 2
      var g2 = Math.max(gx * gx + gy * gy, 1)
      root.turn += (gx * dy - gy * dx) / g2 * (180 / Math.PI)
      while (root.turn >= 15) {
        root.turn -= 15
        root.stepped(1)
      }
      while (root.turn <= -15) {
        root.turn += 15
        root.stepped(-1)
      }
    }
    onClicked: function(mouse) {
      if (root.dragged) return
      var zone = root.zoneAt(mouse.x, mouse.y)
      if (zone !== "") root.clickedZone(zone)
    }
    onWheel: function(wheel) {
      var dy = wheel.angleDelta.y
      if (dy === 0) return
      root.wheelAccum += dy
      while (root.wheelAccum >= 120) {
        root.wheelAccum -= 120
        root.wheelScrolled(1)
      }
      while (root.wheelAccum <= -120) {
        root.wheelAccum += 120
        root.wheelScrolled(-1)
      }
      wheel.accepted = true
    }
  }
}
