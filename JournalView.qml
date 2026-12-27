import QtQuick
import qs.Commons as Commons
import qs.Ui

Column {
  id: root
  required property var catalog
  property bool active: false
  property string activeProfile: ""
  property var journalService: null
  property var report: null
  property bool failed: false
  property color ink: Commons.Color.foreground
  property string panelFont: Commons.Style.font.family
  spacing: Commons.Style.space(8)

  function measure(value, unit, decimals) {
    return typeof value === "number" && isFinite(value)
      ? catalog.t(unit).arg(Commons.I18n.formatNumber(value, decimals)) : "—"
  }

  function time(value) {
    const locale = Qt.locale(Commons.I18n.formatLocale)
    return new Date(value * 1000).toLocaleString(locale, "ddd HH:mm")
  }

  Label {
    width: parent.width
    text: root.catalog.t("today").arg(root.measure(root.report ? root.report.todayWh : null, "wattHours", 1))
    font.bold: true
    font.pixelSize: Commons.Style.font.title
  }
  HistoryTimeline {
    width: parent.width
    catalog: root.catalog
    active: root.active
    activeProfile: root.activeProfile
    journalService: root.journalService
    ink: root.ink
    panelFont: root.panelFont
  }
  PanelSectionHeader {
    width: parent.width
    foreground: root.ink
    fontFamily: root.panelFont
    text: root.catalog.t("sessions").toUpperCase()
  }
  Label {
    width: parent.width
    visible: root.failed || !root.report || root.report.sessions.length === 0
    text: root.catalog.t(root.failed ? "journalError" : root.report ? "noSessions" : "journalLoading")
    opacity: 0.7
  }

  Repeater {
    model: root.report ? root.report.sessions : []
    delegate: Column {
      id: row
      required property var modelData
      width: root.width
      spacing: Commons.Style.space(3)
      PanelSeparator { foreground: root.ink }
      Label {
        width: parent.width
        text: root.catalog.t(row.modelData.flow === "charge" ? "chargeSession" : "dischargeSession")
          + " · " + root.catalog.t("sessionRange").arg(root.time(row.modelData.start))
            .arg(row.modelData.current ? root.catalog.t("now") : root.time(row.modelData.end))
        font.bold: true
      }
      Label {
        width: parent.width
        text: root.catalog.t("sessionDetails")
          .arg(root.measure(row.modelData.startPercent, "percent", 0))
          .arg(root.measure(row.modelData.endPercent, "percent", 0))
          .arg(root.measure(row.modelData.watts, "watts", 1))
          .arg(root.measure(row.modelData.wh, "wattHours", 1))
        opacity: 0.72
      }
    }
  }

  Label {
    width: parent.width
    text: root.catalog.t("journalFootnote")
    font.pixelSize: Commons.Style.font.caption
    opacity: 0.65
  }

  component Label: Text {
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    color: root.ink
    font.family: root.panelFont
    font.pixelSize: Commons.Style.font.bodySmall
  }
}
