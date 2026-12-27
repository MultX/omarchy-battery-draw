import QtQuick
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui
import "History.js" as History

Column {
  id: root
  required property var catalog
  property bool active: false
  property string activeProfile: ""
  property var journalService: null
  property color ink: Commons.Color.foreground
  property string panelFont: Commons.Style.font.family
  property int hours: 3
  property int requestedHours: 0
  property bool failed: false
  property var timeline: null
  readonly property var hoveredSample: timeline && pointer.containsMouse
    ? History.nearestSample(timeline.samples, graph.timeAt(pointer.mouseX),
      Math.max(timeline.gap / 2, (timeline.end - timeline.start) / (2 * Math.max(1, graph.width)))) : null
  readonly property var reading: !timeline || timeline.samples.length === 0 ? null
    : pointer.containsMouse ? hoveredSample : timeline.samples[timeline.samples.length - 1]
  readonly property var profileAverages: timeline ? History.profileStats(timeline) : []
  spacing: Commons.Style.space(5)

  function refresh() {
    if (!active || query.running) return
    requestedHours = hours
    const journalPath = decodeURIComponent(String(Qt.resolvedUrl("battery-journal")).replace(/^(?:file|qs):\/\//, ""))
    query.command = [journalPath, "timeline", String(requestedHours)]
    query.running = true
  }

  function choose(hours) {
    if (root.hours === hours) return
    root.hours = hours
    root.timeline = null
    root.failed = false
    root.refresh()
  }

  function timeLabel(stamp, withDate) {
    const locale = Qt.locale(Commons.I18n.formatLocale)
    return new Date(stamp * 1000).toLocaleString(locale, withDate ? "dd.MM HH:mm" : "HH:mm")
  }

  function measure(value, unit, decimals) {
    return typeof value === "number" ? catalog.t(unit).arg(Commons.I18n.formatNumber(value, decimals)) : "—"
  }

  function profileName(profile) {
    return History.powerProfiles.indexOf(profile) === -1 ? "—" : catalog.t("profileName." + profile)
  }

  function durationText(seconds) {
    if (seconds < 60) return catalog.t("underMinute")
    const parts = History.durationParts(seconds)
    const n = value => Commons.I18n.formatNumber(value, 0)
    return parts.hours > 0 ? catalog.t("hoursMinutes").arg(n(parts.hours)).arg(n(parts.minutes))
      : catalog.t("minutes").arg(n(parts.minutes))
  }

  function readingText() {
    if (failed) return catalog.t("journalError")
    if (!timeline) return catalog.t("journalLoading")
    if (timeline.samples.length === 0) return catalog.t("timelineEmpty")
    if (!reading) return catalog.t("timelineGap")
    const flow = reading[1] === "charge" ? "chargeSession" : reading[1] === "discharge" ? "dischargeSession" : "timelineIdle"
    return catalog.t("timelineReading").arg(timeLabel(reading[0], hours === 24))
      .arg(measure(reading[2], "percent", 0)).arg(measure(reading[3], "watts", 1)).arg(catalog.t(flow))
      .arg(profileName(reading[4]))
  }

  onActiveChanged: if (active) refresh()

  Process {
    id: query
    stdout: StdioCollector {
      onStreamFinished: {
        if (root.requestedHours !== root.hours) return
        root.timeline = History.parseTimeline(text)
        root.failed = root.timeline === null
      }
    }
    onExited: function (code) {
      if (root.requestedHours !== root.hours) Qt.callLater(root.refresh)
      else if (code !== 0) root.failed = true
    }
  }

  Timer {
    interval: 30000
    running: root.active && !root.journalService
    repeat: true
    onTriggered: root.refresh()
  }

  Connections {
    target: root.journalService
    function onSampleRecorded() { root.refresh() }
  }

  Item {
    width: parent.width
    implicitHeight: Math.max(header.implicitHeight, rangeButtons.implicitHeight)
    PanelSectionHeader {
      id: header
      anchors.left: parent.left
      anchors.right: rangeButtons.left
      anchors.rightMargin: Commons.Style.space(6)
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideRight
      text: root.catalog.t("timelineTitle").toUpperCase()
      foreground: root.ink
      fontFamily: root.panelFont
    }
    Row {
      id: rangeButtons
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Commons.Style.space(4)
      Repeater {
        model: [3, 24]
        delegate: Button {
          required property int modelData
          text: root.catalog.t("hours").arg(Commons.I18n.formatNumber(modelData, 0))
          fontSize: Commons.Style.font.caption
          fontFamily: root.panelFont
          foreground: root.ink
          verticalPadding: Commons.Style.space(3)
          horizontalPadding: Commons.Style.space(6)
          bordered: true
          active: root.hours === modelData
          onClicked: root.choose(modelData)
        }
      }
    }
  }

  Item {
    id: plot
    width: parent.width
    height: Commons.Style.space(132)
    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true
    readonly property real gutter: Math.max(levelMax.implicitWidth, powerMax.implicitWidth,
      profileAxis.implicitWidth) + Commons.Style.space(5)

    TimelineLabel {
      id: levelMax
      y: graph.levelTop
      text: root.measure(100, "percent", 0)
    }
    TimelineLabel {
      y: graph.levelBottom - height
      text: root.measure(0, "percent", 0)
    }
    TimelineLabel {
      id: powerMax
      y: graph.powerTop
      text: root.measure(graph.powerCeiling, "watts", 0)
    }
    TimelineLabel {
      y: graph.powerBottom - height
      text: root.measure(0, "watts", 0)
    }
    TimelineLabel {
      id: profileAxis
      y: graph.profileY + (3 - height) / 2
      text: root.catalog.t("profileAxis")
    }

    Rectangle {
      anchors.fill: parent
      anchors.leftMargin: plot.gutter
      radius: Commons.Style.space(4)
      color: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.05)
      TimelineGraph {
        id: graph
        anchors.fill: parent
        timeline: root.timeline
        selected: root.hoveredSample
        ink: root.ink
        MouseArea {
          id: pointer
          anchors.fill: parent
          hoverEnabled: true
          acceptedButtons: Qt.NoButton
        }
      }
    }
  }

  Item {
    width: parent.width
    implicitHeight: firstTick.implicitHeight
    visible: root.timeline !== null
    LayoutMirroring.enabled: false
    TimelineLabel {
      id: firstTick
      anchors.left: parent.left
      anchors.leftMargin: plot.gutter
      text: root.timeline ? root.timeLabel(root.timeline.start, root.hours === 24) : ""
    }
    TimelineLabel {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.horizontalCenterOffset: plot.gutter / 2
      text: root.timeline ? root.timeLabel((root.timeline.start + root.timeline.end) / 2, false) : ""
    }
    TimelineLabel {
      anchors.right: parent.right
      text: root.timeline ? root.timeLabel(root.timeline.end, root.hours === 24) : ""
    }
  }

  Flow {
    width: parent.width
    spacing: Commons.Style.space(10)
    LegendKey { color: root.ink; text: root.catalog.t("timelineLevel") }
    LegendKey { color: graph.chargeColor; text: root.catalog.t("chargeSession") }
    LegendKey { color: graph.dischargeColor; text: root.catalog.t("dischargeSession") }
  }
  Flow {
    width: parent.width
    spacing: Commons.Style.space(8)
    Repeater {
      model: History.powerProfiles
      delegate: LegendKey {
        required property string modelData
        color: graph.profileColors[modelData]
        text: root.profileName(modelData)
      }
    }
  }
  TimelineLabel {
    width: parent.width
    text: root.catalog.t("profileNow").arg(root.profileName(root.activeProfile))
    font.bold: true
    opacity: 1
  }
  TimelineLabel {
    width: parent.width
    wrapMode: Text.WordWrap
    opacity: 1
    text: root.readingText()
  }
  PanelSectionHeader {
    width: parent.width
    foreground: root.ink
    fontFamily: root.panelFont
    text: root.catalog.t("profileAveragesTitle").toUpperCase()
    visible: root.timeline !== null
  }
  TimelineLabel {
    width: parent.width
    wrapMode: Text.WordWrap
    text: root.catalog.t("profileAveragesEmpty")
    visible: root.timeline !== null && root.profileAverages.length === 0
  }
  Repeater {
    model: root.profileAverages
    delegate: TimelineLabel {
      required property var modelData
      width: parent.width
      wrapMode: Text.WordWrap
      text: root.catalog.t("profileAverage").arg(root.profileName(modelData.profile))
        .arg(root.measure(modelData.watts, "watts", 1)).arg(root.durationText(modelData.seconds))
    }
  }
  TimelineLabel {
    width: parent.width
    wrapMode: Text.WordWrap
    text: root.catalog.t("profileAveragesNote")
    visible: root.profileAverages.length > 0
  }

  component TimelineLabel: Text {
    textFormat: Text.PlainText
    color: root.ink
    opacity: 0.78
    font.family: root.panelFont
    font.pixelSize: Commons.Style.font.caption
  }

  component LegendKey: Row {
    id: key
    required property color color
    required property string text
    spacing: Commons.Style.space(4)
    Rectangle {
      width: Commons.Style.space(10)
      height: Commons.Style.space(3)
      radius: height / 2
      anchors.verticalCenter: parent.verticalCenter
      color: key.color
    }
    TimelineLabel { text: key.text }
  }
}
