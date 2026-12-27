import QtQuick

Canvas {
  id: graph

  property var samples: []
  property real endTime: 0
  property real duration: 600000
  property real sampleInterval: 10000
  property real ceiling: 5
  property color ink: "white"
  property color accent: "white"

  onSamplesChanged: requestPaint()
  onEndTimeChanged: requestPaint()
  onCeilingChanged: requestPaint()
  onInkChanged: requestPaint()
  onAccentChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()
  onAvailableChanged: if (available) requestPaint()

  onPaint: {
    const ctx = getContext("2d")
    ctx.clearRect(0, 0, width, height)
    if (width < 6 || height < 6) return

    const pad = 3
    const plotWidth = width - 2 * pad
    const plotHeight = height - 2 * pad
    const startTime = endTime - duration

    ctx.strokeStyle = ink
    ctx.fillStyle = ink
    ctx.globalAlpha = 0.22
    ctx.lineWidth = 1
    ctx.setLineDash([])
    ctx.beginPath()
    for (let row = 0; row <= 4; row++) {
      const y = pad + row * plotHeight / 4
      ctx.moveTo(pad, y)
      ctx.lineTo(width - pad, y)
    }
    ctx.stroke()

    ctx.lineWidth = 2
    ctx.lineCap = "round"
    ctx.globalAlpha = 1
    for (const flow of ["discharge", "charge"]) {
      const color = flow === "charge" ? accent : ink
      ctx.strokeStyle = color
      ctx.fillStyle = color
      ctx.setLineDash(flow === "charge" ? [4, 3] : [])
      let previous = null
      const starts = []
      ctx.beginPath()
      for (const point of samples) {
        if (point.flow !== flow) {
          previous = null
          continue
        }
        const x = pad + plotWidth * (point.time - startTime) / duration
        const y = height - pad - plotHeight * point.watts / ceiling
        if (previous && point.time - previous.time <= sampleInterval * 1.5) {
          ctx.lineTo(x, y)
        } else {
          ctx.moveTo(x, y)
          starts.push([x, y])
        }
        previous = point
      }
      ctx.stroke()
      for (const [x, y] of starts) {
        ctx.beginPath()
        ctx.arc(x, y, 1.8, 0, Math.PI * 2)
        ctx.fill()
      }
    }
  }
}
