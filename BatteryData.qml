import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import "History.js" as Data

Item {
  id: root
  visible: false

  readonly property var device: UPower.displayDevice
  readonly property bool present: !!(device && device.isPresent)
  readonly property var physicalBattery: {
    const batteries = UPower.devices.values.filter(device => device.ready && device.isPresent && device.isLaptopBattery)
    return batteries.length === 1 ? batteries[0] : null
  }
  readonly property string batteryName: {
    const name = physicalBattery ? physicalBattery.nativePath : ""
    return /^BAT[0-9]+$/.test(name) ? name : ""
  }
  readonly property string sysfsPath: {
    const name = physicalBattery ? physicalBattery.nativePath : ""
    return /^[A-Za-z0-9_-]+$/.test(name) ? "/sys/class/power_supply/" + name + "/" : ""
  }
  readonly property real fraction: present ? Math.max(0, Math.min(device.percentage, 1)) : 0
  readonly property string flow: !present ? "idle"
    : device.state === UPowerDeviceState.Discharging ? "discharge"
    : device.state === UPowerDeviceState.Charging ? "charge" : "idle"
  readonly property string status: flow !== "idle" ? flow
    : !present ? "idle"
    : device.state === UPowerDeviceState.PendingCharge ? "pending"
    : device.state === UPowerDeviceState.FullyCharged && fraction >= 0.99 ? "full"
    : device.state === UPowerDeviceState.Empty ? "empty" : "idle"
  readonly property var watts: {
    if (flow === "idle") return null
    const rate = Math.abs(device.changeRate)
    return Data.validRate(rate) ? rate : null
  }
  readonly property var energy: present && device.energyCapacity > 0 ? device.energy : null
  readonly property var maximum: present && device.energyCapacity > 0 ? device.energyCapacity : null
  readonly property var design: {
    const microWh = Data.unsignedInteger(designFile.text())
    return microWh > 0 ? microWh / 1000000 : null
  }
  readonly property var health: physicalBattery && physicalBattery.healthSupported &&
    physicalBattery.healthPercentage > 0 ? physicalBattery.healthPercentage : null
  readonly property var cycles: Data.unsignedInteger(cycleFile.text())
  readonly property var chargeStartThreshold: Data.unsignedInteger(chargeStartFile.text())
  readonly property var chargeEndThreshold: Data.unsignedInteger(chargeEndFile.text())
  readonly property bool chargeLimitSupported: batteryName !== "" && chargeEndThreshold !== null && chargeEndThreshold >= 0 && chargeEndThreshold <= 100
  readonly property real seconds: flow === "discharge" ? device.timeToEmpty
    : flow === "charge" ? device.timeToFull : 0

  function refreshDetails() {
    if (sysfsPath !== "") {
      cycleFile.reload()
      designFile.reload()
      chargeStartFile.reload()
      chargeEndFile.reload()
    }
  }

  FileView {
    id: cycleFile
    path: root.sysfsPath === "" ? "" : root.sysfsPath + "cycle_count"
    printErrors: false
  }
  FileView {
    id: designFile
    path: root.sysfsPath === "" ? "" : root.sysfsPath + "energy_full_design"
    printErrors: false
  }
  FileView {
    id: chargeStartFile
    path: root.sysfsPath === "" ? "" : root.sysfsPath + "charge_control_start_threshold"
    printErrors: false
  }
  FileView {
    id: chargeEndFile
    path: root.sysfsPath === "" ? "" : root.sysfsPath + "charge_control_end_threshold"
    printErrors: false
  }
}
