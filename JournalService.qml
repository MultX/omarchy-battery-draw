import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower

Item {
  id: root
  property bool pending: false
  signal sampleRecorded()
  readonly property string journalPath:
    decodeURIComponent(String(Qt.resolvedUrl("battery-journal")).replace(/^(?:file|qs):\/\//, ""))

  function requestSample() {
    if (battery.present) transition.restart()
  }

  function record() {
    if (!battery.present) return
    if (writer.running) {
      pending = true
      return
    }
    pending = false
    const sample = { flow: battery.flow, onBattery: UPower.onBattery, watts: battery.watts, percent: battery.fraction * 100,
      energy: battery.energy, seconds: battery.seconds > 0 ? battery.seconds : null }
    writer.command = [journalPath, "record", JSON.stringify(sample)]
    writer.running = true
  }

  BatteryData { id: battery }

  Timer {
    id: sampler
    interval: 60000
    running: battery.present
    repeat: true
    triggeredOnStart: true
    onTriggered: root.record()
  }

  Connections {
    target: battery
    function onFlowChanged() {
      // Coalesce UPower's related state and rate changes before sampling.
      root.requestSample()
    }
  }

  Connections {
    target: UPower
    function onOnBatteryChanged() {
      root.requestSample()
    }
  }

  Connections {
    target: PowerProfiles
    function onProfileChanged() { root.requestSample() }
  }

  Timer {
    id: transition
    interval: 1000
    onTriggered: root.record()
  }

  Process {
    id: writer
    onExited: function (code) {
      if (code !== 0) console.warn("Battery Draw could not write the local journal")
      else root.sampleRecorded()
      if (root.pending) Qt.callLater(root.record)
    }
  }
}
