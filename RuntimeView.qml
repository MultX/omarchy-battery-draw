import QtQuick
import qs.Commons as Commons
import qs.Ui

Column {
  id: root
  required property var catalog
  property var report: null
  property bool failed: false
  property color ink: Commons.Color.foreground
  property string panelFont: Commons.Style.font.family
  readonly property var runs: report ? report.runtime : []
  spacing: Commons.Style.space(8)

  function date(value) {
    const locale = Qt.locale(Commons.I18n.formatLocale)
    return new Date(value * 1000).toLocaleString(locale, "dd.MM HH:mm")
  }

  function duration(seconds) {
    if (seconds > 0 && seconds < 60) return catalog.t("underMinute")
    const minutes = Math.floor(seconds / 60)
    const n = value => Commons.I18n.formatNumber(value, 0)
    return minutes >= 60 ? catalog.t("hoursMinutes").arg(n(Math.floor(minutes / 60))).arg(n(minutes % 60))
      : catalog.t("minutes").arg(n(minutes))
  }

  function level(value) {
    return typeof value === "number" && isFinite(value)
      ? catalog.t("percent").arg(Commons.I18n.formatNumber(value, 0)) : "—"
  }

  RuntimeLabel {
    width: parent.width
    text: root.catalog.t("runtimeHeading")
    font.bold: true
    font.pixelSize: Commons.Style.font.title
  }
  RuntimeLabel {
    width: parent.width
    visible: root.failed || root.runs.length === 0
    text: root.catalog.t(root.failed ? "journalError" : root.report ? "noRuntime" : "journalLoading")
    opacity: 0.7
  }

  Repeater {
    model: root.runs
    delegate: Column {
      id: run
      required property var modelData
      readonly property real off: modelData.screenOffAwake + modelData.sleep
      width: root.width
      spacing: Commons.Style.space(4)

      PanelSeparator { foreground: root.ink }
      RuntimeLabel {
        width: parent.width
        text: root.catalog.t(run.modelData.current ? "runtimeCurrent" : "runtimePast")
          .arg(root.duration(run.modelData.screenOn + run.off))
        font.bold: true
      }
      RuntimeLabel {
        width: parent.width
        text: root.catalog.t("sessionRange").arg(root.date(run.modelData.start))
          .arg(run.modelData.current ? root.catalog.t("now") : root.date(run.modelData.end))
          + " · " + root.catalog.t("sessionRange").arg(root.level(run.modelData.startPercent))
            .arg(root.level(run.modelData.endPercent))
        opacity: 0.72
      }
      RuntimeMetric { label: root.catalog.t("screenOn"); value: root.duration(run.modelData.screenOn) }
      RuntimeMetric { label: root.catalog.t("screenOff"); value: root.duration(run.off) }
      RuntimeMetric { label: root.catalog.t("sleepIncluded"); value: root.duration(run.modelData.sleep) }
      RuntimeMetric {
        visible: run.modelData.unknown >= 1
        label: root.catalog.t("unobserved")
        value: root.duration(run.modelData.unknown)
      }
    }
  }

  RuntimeLabel {
    width: parent.width
    text: root.catalog.t("runtimeFootnote")
    font.pixelSize: Commons.Style.font.caption
    opacity: 0.7
  }

  component RuntimeMetric: Item {
    id: metric
    required property string label
    required property string value
    width: parent.width
    implicitHeight: Math.max(labelText.implicitHeight, valueText.implicitHeight)
    RuntimeLabel {
      id: labelText
      anchors.left: parent.left
      anchors.right: valueText.left
      anchors.rightMargin: Commons.Style.space(8)
      text: metric.label
      opacity: 0.72
    }
    RuntimeLabel {
      id: valueText
      anchors.right: parent.right
      text: metric.value
    }
  }

  component RuntimeLabel: Text {
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    color: root.ink
    font.family: root.panelFont
    font.pixelSize: Commons.Style.font.bodySmall
  }
}
