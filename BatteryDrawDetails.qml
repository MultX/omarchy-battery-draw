import QtQuick
import QtQuick.Controls as Controls
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Commons as Commons
import qs.Ui
import "History.js" as History

Column {
  id: root

  required property var bar
  required property Item battery
  required property Item chargeControl
  required property var journalService
  required property string activeProfile
  required property string section
  required property bool active
  required property real maximumHeight
  required property var samples
  required property real endTime
  required property int windowMs
  required property int intervalMs

  signal sectionRequested(string section)
  signal overviewRequested()

  readonly property color ink: bar ? bar.foreground : Commons.Color.foreground
  readonly property string panelFont: bar ? bar.fontFamily : Commons.Style.font.family
  readonly property var stats: History.summarize(samples)
  property var journalReport: null
  property bool journalError: false
  readonly property var observedWh: journalReport && journalReport.observed ? journalReport.observed.wh : null
  readonly property var observedHealth: observedWh !== null && observedWh !== undefined && battery.design
    ? observedWh / battery.design * 100 : null
  readonly property string journalPath:
    decodeURIComponent(String(Qt.resolvedUrl("battery-journal")).replace(/^(?:file|qs):\/\//, ""))

  spacing: Commons.Style.space(8)
  height: Math.min(implicitHeight, Math.max(0, maximumHeight))
  clip: true

  function formatValue(value, unit, decimals) {
    if (typeof value !== "number" || !isFinite(value)) return "—"
    const number = Commons.I18n.formatNumber(value, decimals)
    return unit === "" ? number : strings.t(unit).arg(number)
  }

  function timeText(seconds) {
    const parts = History.durationParts(seconds)
    if (!parts) return "—"
    const minutes = Commons.I18n.formatNumber(parts.minutes, 0)
    if (parts.hours === 0) return strings.t("minutes").arg(minutes)
    const hours = Commons.I18n.formatNumber(parts.hours, 0)
    return parts.minutes === 0 ? strings.t("hours").arg(hours)
      : strings.t("hoursMinutes").arg(hours).arg(minutes)
  }

  function observedText() {
    if (observedWh === null || observedWh === undefined) return "—"
    const wh = formatValue(observedWh, "wattHours", 1)
    return observedHealth === null || observedHealth === undefined
      ? wh : wh + " · " + formatValue(observedHealth, "percent", 0)
  }

  function chargeStatusText() {
    if (chargeControl.failed) return strings.t("chargeLimitError")
    if (chargeControl.mode === "once") return strings.t("chargeFullActive")
    if (battery.chargeEndThreshold === null || battery.chargeEndThreshold >= 100)
      return strings.t("chargeLimitUnlimited")
    const stop = Commons.I18n.formatNumber(battery.chargeEndThreshold, 0)
    if (battery.chargeStartThreshold === null) return strings.t("chargeLimitStopOnly").arg(stop)
    return strings.t("chargeLimitStatus")
      .arg(Commons.I18n.formatNumber(battery.chargeStartThreshold, 0)).arg(stop)
  }

  function refreshJournal() {
    if (active && !journalQuery.running) journalQuery.running = true
  }

  function moveCursor(dx, dy) {
    if (section === "appsTab") appsView.moveCursor(dx, dy)
  }

  function activateCursor() {
    if (section === "appsTab") appsView.activateCursor()
  }

  onActiveChanged: if (active) refreshJournal()
  onSectionChanged: {
    viewport.contentY = 0
    refreshJournal()
  }

  Commons.Translations {
    id: strings
    directory: String(Qt.resolvedUrl("i18n")).replace(/^qs:\/\//, "file://")
  }

  Process {
    id: journalQuery
    command: [root.journalPath, "report"]
    stdout: StdioCollector {
      onStreamFinished: {
        root.journalReport = History.parseJournal(text)
        root.journalError = root.journalReport === null
      }
    }
    onExited: function (code) { if (code !== 0) root.journalError = true }
  }

  Timer {
    interval: 30000
    running: root.active && !root.journalService
    repeat: true
    onTriggered: root.refreshJournal()
  }

  Connections {
    target: root.journalService
    function onSampleRecorded() { root.refreshJournal() }
  }

  Timer {
    id: liveTimer
    running: root.active && root.section === "appsTab" && appsView.live
    interval: 10000
    repeat: true
    triggeredOnStart: true
    onRunningChanged: if (!running && appsView) {
      appsView.liveReport = null
      appsView.liveFailed = false
    }
    onTriggered: if (!liveQuery.running) liveQuery.running = true
  }

  Process {
    id: liveQuery
    command: [root.journalPath, "live-apps"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (!liveTimer.running) return
        const parsed = History.parseJournal(text)
        appsView.liveFailed = !parsed
        appsView.liveReport = parsed
      }
    }
    onExited: function (code) { if (code !== 0 && liveTimer.running) appsView.liveFailed = true }
  }

  Button {
    id: backButton
    iconText: "‹"
    text: strings.t("powerOverview")
    fontFamily: root.panelFont
    fontSize: Commons.Style.font.bodySmall
    foreground: root.ink
    horizontalPadding: Commons.Style.space(6)
    verticalPadding: Commons.Style.space(3)
    onClicked: root.overviewRequested()
  }

  Row {
    id: tabs
    width: parent.width
    spacing: Commons.Style.space(2)
    Repeater {
      model: ["liveTab", "journalTab", "screenTab", "appsTab"]
      delegate: Button {
        required property string modelData
        width: (tabs.width - tabs.spacing * 3) / 4
        text: strings.t(modelData)
        fontFamily: root.panelFont
        fontSize: Commons.Style.font.bodySmall
        foreground: root.ink
        horizontalPadding: Commons.Style.space(3)
        selected: root.section === modelData
        onClicked: root.sectionRequested(modelData)
      }
    }
  }

  Flickable {
    id: viewport
    width: parent.width
    height: Math.min(contentHeight, Math.max(0, root.maximumHeight - backButton.height - tabs.height - root.spacing * 2))
    contentWidth: width
    contentHeight: root.section === "liveTab" ? liveContent.implicitHeight
      : root.section === "journalTab" ? journalView.implicitHeight
      : root.section === "screenTab" ? runtimeView.implicitHeight
      : root.section === "appsTab" ? appsView.implicitHeight : 0
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    clip: true

    Controls.ScrollBar.vertical: Controls.ScrollBar {
      policy: viewport.interactive ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
      padding: 0
      background: null
      contentItem: Rectangle {
        implicitWidth: Commons.Style.space(3)
        implicitHeight: implicitWidth
        radius: width / 2
        color: Commons.Util.alpha(root.ink, 0.45)
      }
    }

    JournalView {
      id: journalView
      width: viewport.width
      visible: root.section === "journalTab"
      active: root.active && visible
      catalog: strings
      report: root.journalReport
      activeProfile: root.activeProfile
      journalService: root.journalService
      failed: root.journalError
      ink: root.ink
      panelFont: root.panelFont
    }

    RuntimeView {
      id: runtimeView
      width: viewport.width
      visible: root.section === "screenTab"
      catalog: strings
      report: root.journalReport
      failed: root.journalError
      ink: root.ink
      panelFont: root.panelFont
    }

    AppsView {
      id: appsView
      width: viewport.width
      visible: root.section === "appsTab"
      catalog: strings
      report: root.journalReport
      failed: root.journalError
      dischargeWatts: root.battery.flow === "discharge" ? root.battery.watts : null
      ink: root.ink
      panelFont: root.panelFont
      onListChanged: viewport.contentY = 0
    }

    Column {
      id: liveContent
      width: viewport.width
      visible: root.section === "liveTab"
      spacing: Commons.Style.space(10)

      Grid {
        id: keyStats
        width: parent.width
        columns: width >= Commons.Style.space(330) ? 2 : 1
        columnSpacing: Commons.Style.space(16)
        rowSpacing: Commons.Style.space(5)
        readonly property real cellWidth: (width - columnSpacing * (columns - 1)) / columns
        Metric {
          width: keyStats.cellWidth
          label: strings.t("power")
          value: root.formatValue(root.battery.watts, "watts", 1)
        }
        Metric {
          width: keyStats.cellWidth
          label: strings.t(root.battery.flow === "charge" ? "untilFull" : "timeLeft")
          value: root.timeText(root.battery.seconds)
        }
      }

      Column {
        width: parent.width
        spacing: Commons.Style.space(5)
        PanelSectionHeader {
          foreground: root.ink
          fontFamily: root.panelFont
          text: strings.t("graph").toUpperCase()
        }
        Rectangle {
          width: parent.width
          height: Commons.Style.space(66)
          radius: Commons.Style.cornerRadius
          color: Commons.Util.alpha(root.ink, 0.05)
          PowerGraph {
            anchors.fill: parent
            anchors.margins: Commons.Style.space(5)
            samples: root.samples
            endTime: root.endTime
            duration: root.windowMs
            sampleInterval: root.intervalMs
            ceiling: root.stats.ceiling
            ink: root.ink
            accent: Commons.Color.accent
            LayoutMirroring.enabled: false
            PlainLabel {
              anchors.centerIn: parent
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              visible: root.samples.length === 0
              text: strings.t("noSamples")
            }
            PlainLabel {
              anchors.top: parent.top
              anchors.left: parent.left
              anchors.margins: Commons.Style.space(5)
              opacity: 0.65
              visible: root.samples.length > 0
              text: root.formatValue(root.stats.ceiling, "watts", 0)
            }
          }
        }
        Item {
          width: parent.width
          implicitHeight: Math.max(fromLabel.implicitHeight, toLabel.implicitHeight)
          LayoutMirroring.enabled: false
          PlainLabel { id: fromLabel; anchors.left: parent.left; text: strings.t("start"); opacity: 0.65 }
          PlainLabel { id: toLabel; anchors.right: parent.right; text: strings.t("now"); opacity: 0.65 }
        }
        PlainLabel {
          width: parent.width
          opacity: 0.7
          font.pixelSize: Commons.Style.font.caption
          text: strings.t("legend")
        }
        Grid {
          id: graphStats
          width: parent.width
          columns: width >= Commons.Style.space(330) ? 2 : 1
          columnSpacing: Commons.Style.space(16)
          rowSpacing: Commons.Style.space(5)
          readonly property real cellWidth: (width - columnSpacing * (columns - 1)) / columns
          Metric { width: graphStats.cellWidth; label: strings.t("average"); value: root.formatValue(root.stats.average, "watts", 1) }
          Metric { width: graphStats.cellWidth; label: strings.t("peak"); value: root.formatValue(root.stats.peak, "watts", 1) }
        }
      }

      PanelSeparator { foreground: root.ink }

      Column {
        width: parent.width
        spacing: Commons.Style.space(5)
        PanelSectionHeader {
          foreground: root.ink
          fontFamily: root.panelFont
          text: strings.t("batteryDetails").toUpperCase()
        }
        Grid {
          id: batteryStats
          width: parent.width
          columns: width >= Commons.Style.space(330) ? 2 : 1
          columnSpacing: Commons.Style.space(16)
          rowSpacing: Commons.Style.space(4)
          readonly property real cellWidth: (width - columnSpacing * (columns - 1)) / columns
          Metric { width: batteryStats.cellWidth; label: strings.t("remaining"); value: root.formatValue(root.battery.energy, "wattHours", 1) }
          Metric { width: batteryStats.cellWidth; label: strings.t("health"); value: root.formatValue(root.battery.health, "percent", 0) }
          Metric { width: batteryStats.cellWidth; label: strings.t("maximum"); value: root.formatValue(root.battery.maximum, "wattHours", 1) }
          Metric { width: batteryStats.cellWidth; label: strings.t("observed"); value: root.observedText() }
          Metric { width: batteryStats.cellWidth; label: strings.t("design"); value: root.formatValue(root.battery.design, "wattHours", 1) }
          Metric { width: batteryStats.cellWidth; label: strings.t("cycles"); value: root.formatValue(root.battery.cycles, "", 0) }
        }
        PlainLabel {
          width: parent.width
          visible: root.observedWh !== null && root.observedWh !== undefined
          opacity: 0.65
          font.pixelSize: Commons.Style.font.caption
          text: strings.t("observedNote")
        }
      }

      PanelSeparator { foreground: root.ink; visible: root.chargeControl.available }

      Column {
        visible: root.chargeControl.available
        width: parent.width
        spacing: Commons.Style.space(6)
        PanelSectionHeader {
          foreground: root.ink
          fontFamily: root.panelFont
          text: strings.t("chargeLimit").toUpperCase()
        }
        PlainLabel {
          width: parent.width
          color: root.chargeControl.failed ? Commons.Color.urgent : root.ink
          opacity: root.chargeControl.failed ? 1 : 0.7
          font.pixelSize: Commons.Style.font.caption
          text: root.chargeStatusText()
        }
        Row {
          id: chargeRow
          width: parent.width
          spacing: Commons.Style.space(6)
          Repeater {
            model: root.chargeControl.presets
            delegate: Button {
              required property int modelData
              width: (chargeRow.width - (root.chargeControl.presets.length - 1) * chargeRow.spacing) / root.chargeControl.presets.length
              text: strings.t("percent").arg(Commons.I18n.formatNumber(modelData, 0))
              fontFamily: root.panelFont
              fontSize: Commons.Style.font.bodySmall
              foreground: root.ink
              bordered: true
              horizontalPadding: Commons.Style.space(6)
              selected: root.chargeControl.mode !== "once" && root.battery.chargeEndThreshold === modelData
              enabled: !root.chargeControl.busy
              onClicked: root.chargeControl.selectPreset(modelData)
            }
          }
        }
        PlainLabel {
          width: parent.width
          visible: UPower.onBattery
          opacity: 0.65
          font.pixelSize: Commons.Style.font.caption
          text: strings.t("chargeLimitOnBattery")
        }
      }
    }
  }

  component Metric: Item {
    id: metric
    required property string label
    required property string value
    implicitHeight: Math.max(keyLabel.implicitHeight, valueLabel.implicitHeight)
    PlainLabel {
      id: keyLabel
      anchors.left: parent.left
      anchors.right: valueLabel.left
      anchors.rightMargin: Commons.Style.space(6)
      opacity: 0.68
      text: metric.label
    }
    PlainLabel {
      id: valueLabel
      anchors.right: parent.right
      text: metric.value
    }
  }

  component PlainLabel: Text {
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    color: root.ink
    font.family: root.panelFont
    font.pixelSize: Commons.Style.font.bodySmall
  }
}
