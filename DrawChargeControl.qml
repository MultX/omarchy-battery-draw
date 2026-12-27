import QtQuick
import Quickshell.Io

Item {
  id: root
  visible: false

  required property Item battery
  readonly property bool available: battery.chargeLimitSupported
  readonly property bool busy: chargeCommand.running
  property bool failed: false
  readonly property string mode: battery.chargeEndThreshold > 0 && battery.chargeEndThreshold < 100
    ? "on" : (fullChargeRequested && battery.chargeEndThreshold === 100 ? "once" : "off")
  readonly property int target: battery.chargeEndThreshold > 0 && battery.chargeEndThreshold < 100
    ? battery.chargeEndThreshold : lastEnd
  readonly property var presets: [80, 85, 90, 100]

  property bool fullChargeRequested: false
  property int lastStart: 75
  property int lastEnd: 80
  property string pendingAction: ""
  property bool protectRange: false

  signal finished()

  function rememberRange() {
    const end = battery.chargeEndThreshold
    if (typeof end !== "number" || end < 1 || end >= 100) return
    const start = battery.chargeStartThreshold
    lastEnd = end
    lastStart = typeof start === "number" && start >= 0 && start < end
      ? start : Math.max(0, end - 5)
  }

  function helperPath() {
    return decodeURIComponent(String(Qt.resolvedUrl("charge_limit.sh")).replace(/^(?:file|qs):\/\//, ""))
  }

  function applyRange(start, stop) {
    if (!available || busy) return
    if (battery.chargeEndThreshold === stop && battery.chargeStartThreshold === start && !fullChargeRequested) return
    rememberRange()
    failed = false
    pendingAction = "set"
    protectRange = stop === 100
    chargeCommand.command = ["pkexec", helperPath(), "set", battery.batteryName, String(start), String(stop)]
    chargeCommand.running = true
  }

  function selectPreset(stop) {
    if (presets.indexOf(stop) === -1) return
    applyRange(stop === 100 ? 0 : stop - 5, stop)
  }

  function setMode(value) {
    if (!available || busy) return
    if (value === "off") {
      selectPreset(100)
    } else if (value === "once") {
      if (battery.chargeEndThreshold <= 0 || battery.chargeEndThreshold >= 100) return
      rememberRange()
      failed = false
      pendingAction = "fullcharge"
      protectRange = true
      chargeCommand.command = ["pkexec", helperPath(), "fullcharge", battery.batteryName]
      chargeCommand.running = true
    } else if (value === "on") {
      if (mode === "on" && !fullChargeRequested) return
      applyRange(lastStart, lastEnd)
    }
  }

  Component.onCompleted: rememberRange()

  Connections {
    target: root.battery
    function onChargeStartThresholdChanged() {
      if (!root.busy && !root.protectRange && !root.fullChargeRequested) root.rememberRange()
    }
    function onChargeEndThresholdChanged() {
      const end = root.battery.chargeEndThreshold
      if (end !== null && end > 0 && end < 100) {
        root.fullChargeRequested = false
        if (!root.busy && !root.protectRange) root.rememberRange()
      } else if (end === 100) {
        root.protectRange = false
      }
    }
  }

  Process {
    id: chargeCommand
    onExited: function (code) {
      root.failed = code !== 0 && code !== 126
      if (code === 0) root.fullChargeRequested = root.pendingAction === "fullcharge"
      if (code !== 0 || root.battery.chargeEndThreshold === 100) root.protectRange = false
      root.battery.refreshDetails()
      root.finished()
    }
  }

  Timer {
    interval: 10000
    running: root.fullChargeRequested
    repeat: true
    onTriggered: root.battery.refreshDetails()
  }
}
