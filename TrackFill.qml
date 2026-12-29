import QtQuick
import Quickshell.Services.Pipewire
import qs.Commons
import "Color.js" as Tint
import "Visualizer.js" as Visualizer

// The played part of the progress bar, and the visualizer that lives in it.
// At rest every mode is the plain bar; Aurora keeps its colors.
Item {
  id: fill

  property string mode: "None"
  property real fraction: 0
  // ClickWheel's size, as a multiple of the standard one.
  property real zoom: 1
  function sp(px) { return Math.max(1, Math.round(Style.spaceReal(px) * zoom)) }
  property bool playing: false
  // The popup is open with the bar in view.
  property bool shown: false
  property var node: null
  property color toneA: "#ffffff"
  property color toneB: "#ffffff"
  property color toneC: "#ffffff"

  readonly property bool aurora: mode === "Aurora"
  readonly property bool pulse: mode === "Pulse"
  readonly property real played: width * Math.max(0, Math.min(1, fraction || 0))
  readonly property real energy: motion.energy
  readonly property bool moves: shown && mode !== "None" && !Style.reduceMotion

  readonly property int blockSize: Math.max(2, sp(2))
  readonly property int columnWidth: Math.max(3, sp(4))
  readonly property int columnStep: columnWidth + 1
  readonly property int columnCount: pulse ? Math.max(0, Math.floor(width / columnStep)) : 0
  // Room the blocks need above the bar.
  readonly property int headroom: pulse ? Visualizer.BLOCKS * (blockSize + 1) : 0

  property var motion: Visualizer.start()
  property var heights: []
  property real drift: 0

  // Aurora's curtain: rays this far apart, reaching at most `drop` below the bar.
  readonly property int rayStep: Math.max(3, sp(4))
  readonly property int rayCount: aurora ? Math.ceil(width / rayStep) : 0
  readonly property int drop: sp(30)
  property real presence: 0
  property real time: 0
  property var rays: []

  function rest() {
    motion = Visualizer.start()
    heights = []
    presence = 0
    rays = []
  }
  onMovesChanged: if (!moves) rest()
  onModeChanged: rest()

  PwNodePeakMonitor {
    id: speakers
    node: fill.node
    enabled: fill.moves && fill.playing && !!fill.node
  }

  Timer {
    // About as often as PipeWire reports a new level.
    interval: 50
    repeat: true
    // Runs on briefly after a pause, so the bar settles instead of snapping.
    running: fill.moves && (fill.playing || fill.energy > 0 || fill.presence > 0)
    onTriggered: {
      var dt = interval / 1000
      fill.motion = Visualizer.follow(fill.motion, fill.playing ? speakers.peak : 0, dt)
      if (fill.pulse) fill.heights = Visualizer.columns(fill.heights, fill.columnCount, fill.motion, dt)
      if (fill.aurora) {
        fill.presence = Math.max(0, Math.min(1, fill.presence + (fill.playing ? dt : -dt) / 0.9))
        fill.time += dt
        fill.drift = (fill.drift + dt / 14) % 1
        fill.rays = Visualizer.curtain(fill.rayCount, fill.time, fill.energy, fill.presence)
      }
    }
    onRunningChanged: if (!running) fill.heights = []
  }

  function toneAt(at) {
    var rgb = Tint.cycle([
      [toneA.r, toneA.g, toneA.b],
      [toneB.r, toneB.g, toneB.b],
      [toneC.r, toneC.g, toneC.b]
    ], at - drift)
    return Qt.rgba(rgb[0], rgb[1], rgb[2], 1)
  }

  component AuroraBand: Rectangle {
    radius: height / 2
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0.0; color: fill.toneAt(0) }
      GradientStop { position: 0.167; color: fill.toneAt(0.167) }
      GradientStop { position: 0.333; color: fill.toneAt(0.333) }
      GradientStop { position: 0.5; color: fill.toneAt(0.5) }
      GradientStop { position: 0.667; color: fill.toneAt(0.667) }
      GradientStop { position: 0.833; color: fill.toneAt(0.833) }
      GradientStop { position: 1.0; color: fill.toneAt(1) }
    }
  }

  Loader {
    active: fill.aurora
    anchors.fill: parent
    sourceComponent: Item {
      // One pixel per ray, stretched: the smoothing melts the rays together,
      // and there is only a thumbnail to paint and no blur to run.
      Canvas {
        id: curtain
        y: parent.height / 2
        width: Math.max(1, fill.rayCount)
        height: fill.drop
        visible: fill.presence > 0 && fill.played > 1
        smooth: true
        transform: Scale { xScale: fill.rayStep }
        Connections {
          target: fill
          function onRaysChanged() { curtain.requestPaint() }
        }
        onPaint: {
          var ctx = getContext("2d")
          ctx.clearRect(0, 0, width, height)
          var end = fill.played / fill.rayStep
          for (var i = 0; i < fill.rays.length && i < end; i++) {
            var ray = fill.rays[i]
            // Thins out toward both ends of the played part.
            var light = ray.light * Math.min(1, (end - i) / 5, (i + 2) / 4)
            var reach = height * ray.reach
            if (light <= 0 || reach < 1) continue
            var tone = fill.toneAt(i / end)
            var fade = ctx.createLinearGradient(0, 0, 0, reach)
            fade.addColorStop(0, Util.alpha(tone, light))
            fade.addColorStop(0.35, Util.alpha(tone, light * 0.62))
            fade.addColorStop(0.7, Util.alpha(tone, light * 0.2))
            fade.addColorStop(1, Util.alpha(tone, 0))
            ctx.fillStyle = fade
            ctx.fillRect(i, 0, 1, reach)
          }
        }
      }
      AuroraBand {
        width: fill.played
        // Fixed: at this size a swell shows as the bar jumping by whole pixels.
        height: fill.height
      }
    }
  }

  Rectangle {
    visible: !fill.aurora
    width: fill.played
    height: parent.height
    radius: height / 2
    color: "#ffffff"
  }

  Repeater {
    model: fill.columnCount
    Item {
      id: column
      required property int index
      readonly property int blocks: Math.round(fill.heights[index] || 0)
      x: index * fill.columnStep
      visible: blocks > 0 && x + fill.columnWidth <= fill.played
      Repeater {
        model: Visualizer.BLOCKS
        Rectangle {
          required property int index
          visible: index < column.blocks
          y: -(index + 1) * (fill.blockSize + 1)
          width: fill.columnWidth
          height: fill.blockSize
          color: "#ffffff"
        }
      }
    }
  }
}
