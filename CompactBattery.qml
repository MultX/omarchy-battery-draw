import QtQuick
import qs.Commons
import qs.Ui

Item {
  id: root
  required property string chargeText
  required property string fontFamily
  required property color ink
  required property string icon
  property real remainingSeconds: 0
  property string wattText: ""

  readonly property string remainingText: {
    if (!Number.isFinite(remainingSeconds) || remainingSeconds <= 0) return ""
    const minutes = Math.ceil(remainingSeconds / 60)
    const tail = minutes % 60
    return I18n.formatNumber(Math.floor(minutes / 60)) + ":"
      + (tail < 10 ? I18n.formatNumber(0) : "") + I18n.formatNumber(tail)
  }
  readonly property bool showRemaining: remainingText !== ""
  readonly property real textWidth: showRemaining ? Math.max(label.width, estimate.width) : label.width
  implicitWidth: textWidth + battery.paintedWidth
  implicitHeight: battery.height
  LayoutMirroring.enabled: I18n.rightToLeft
  LayoutMirroring.childrenInherit: true

  OpticalGlyph {
    id: label
    anchors.left: parent.left
    anchors.leftMargin: root.textWidth - width
    anchors.verticalCenter: parent.verticalCenter
    anchors.verticalCenterOffset: root.showRemaining ? Style.space(5) : 0
    width: paintedWidth
    height: parent.height
    text: root.wattText === "" ? root.chargeText : root.wattText + "\u2009" + root.chargeText
    fontFamily: root.fontFamily
    fontSize: Style.space(10)
    color: root.ink
  }

  OpticalGlyph {
    id: estimate
    anchors.left: parent.left
    anchors.leftMargin: root.textWidth - width
    anchors.verticalCenter: parent.verticalCenter
    anchors.verticalCenterOffset: -Style.space(5)
    visible: root.showRemaining
    width: paintedWidth
    height: parent.height
    text: root.remainingText
    fontFamily: root.fontFamily
    fontSize: Style.space(9)
    color: root.ink
  }

  OpticalGlyph {
    id: battery
    // Align the icon's painted edge, not the empty sides of its canvas.
    x: (paintedWidth - width) / 2 + (I18n.rightToLeft ? 0 : root.textWidth)
    anchors.verticalCenter: parent.verticalCenter
    width: Math.max(Style.bar.iconCanvas, Style.bar.iconSize)
    height: width
    text: root.icon
    fontFamily: root.fontFamily
    fontSize: Style.bar.iconFont
    paintedSize: Style.bar.iconSize
    color: root.ink
  }
}
