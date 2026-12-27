import QtQuick
import "History.js" as History

Canvas {
  id: graph
  property var timeline: null
  property var selected: null
  property color ink: "white"
  property color chargeColor: "#8bc6a4"
  property color dischargeColor: "#e3a28b"
  readonly property var profileColors: ({ "power-saver": "#72c7cb", "balanced": "#8baee1", "performance": "#c99cda" })
  readonly property real inset: 4
  readonly property real levelTop: inset
  readonly property real levelBottom: height * 0.54
  readonly property real powerTop: levelBottom + 8
  readonly property real powerBottom: height - 18
  readonly property real profileY: height - 6
  readonly property var bands: timeline ? History.timelineBands(timeline) : []
  readonly property var profiles: timeline ? History.timelineBands(timeline, true) : []
  readonly property real powerCeiling: {
    let peak = 0
    if (timeline) for (const row of timeline.samples) if (row[3] !== null) peak = Math.max(peak, row[3])
    return Math.max(5, Math.ceil(peak / 5) * 5)
  }

  function xAt(time) {
    return inset + (time - timeline.start) / (timeline.end - timeline.start) * (width - 2 * inset)
  }

  function timeAt(x) {
    const relative = Math.max(0, Math.min(1, (x - inset) / Math.max(1, width - 2 * inset)))
    return timeline.start + relative * (timeline.end - timeline.start)
  }

  onTimelineChanged: requestPaint()
  onSelectedChanged: requestPaint()
  onInkChanged: requestPaint()
  onChargeColorChanged: requestPaint()
  onDischargeColorChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()
  onAvailableChanged: if (available) requestPaint()
  onVisibleChanged: if (visible) requestPaint()

  function trace(ctx, field, top, bottom, max, color, flow) {
    ctx.strokeStyle = color
    ctx.fillStyle = color
    ctx.lineWidth = 1.7
    ctx.lineCap = "round"
    ctx.setLineDash(flow === "charge" ? [4, 3] : [])
    let previous = null
    const starts = []
    ctx.beginPath()
    for (const row of timeline.samples) {
      if (row[field] === null || (flow && row[1] !== flow)) {
        previous = null
        continue
      }
      const x = xAt(row[0])
      const y = bottom - row[field] / max * (bottom - top)
      if (previous !== null && row[0] - previous[0] <= timeline.gap) ctx.lineTo(x, y)
      else {
        ctx.moveTo(x, y)
        starts.push([x, y])
      }
      previous = row
    }
    ctx.stroke()
    for (const [x, y] of starts) {
      ctx.beginPath()
      ctx.arc(x, y, 1.6, 0, Math.PI * 2)
      ctx.fill()
    }
  }

  onPaint: {
    const ctx = getContext("2d")
    ctx.clearRect(0, 0, width, height)
    if (!timeline || width < 12 || powerBottom <= powerTop) return
    ctx.setLineDash([])
    for (const band of bands) {
      ctx.fillStyle = band.flow === "charge" ? chargeColor : dischargeColor
      const x = xAt(band.start)
      const w = xAt(band.end) - x
      ctx.globalAlpha = 0.12
      ctx.fillRect(x, levelTop, w, powerBottom - levelTop)
      ctx.globalAlpha = 0.85
      ctx.fillRect(x, height - 13, Math.max(0.7, w), 3)
    }
    ctx.globalAlpha = 0.95
    for (const band of profiles) {
      const x = xAt(band.start)
      ctx.fillStyle = profileColors[band.profile]
      ctx.fillRect(x, profileY, Math.max(0.7, xAt(band.end) - x), 3)
    }
    let lastProfile = null
    for (const row of timeline.samples) {
      if (row[4] !== null && row[4] !== lastProfile) {
        ctx.fillStyle = profileColors[row[4]]
        ctx.fillRect(xAt(row[0]) - 1, profileY - 1, 2, 5)
      }
      lastProfile = row[4]
    }
    ctx.strokeStyle = ink
    ctx.globalAlpha = 0.22
    ctx.lineWidth = 1
    ctx.beginPath()
    for (const y of [levelTop, (levelTop + levelBottom) / 2, levelBottom, powerTop, powerBottom]) {
      ctx.moveTo(inset, y)
      ctx.lineTo(width - inset, y)
    }
    ctx.stroke()
    if (selected !== null) {
      const x = xAt(selected[0])
      ctx.globalAlpha = 0.65
      ctx.setLineDash([2, 3])
      ctx.beginPath()
      ctx.moveTo(x, levelTop)
      ctx.lineTo(x, height - 2)
      ctx.stroke()
    }
    ctx.globalAlpha = 1
    trace(ctx, 2, levelTop, levelBottom, 100, ink, "")
    trace(ctx, 3, powerTop, powerBottom, powerCeiling, dischargeColor, "discharge")
    trace(ctx, 3, powerTop, powerBottom, powerCeiling, chargeColor, "charge")
  }
}
