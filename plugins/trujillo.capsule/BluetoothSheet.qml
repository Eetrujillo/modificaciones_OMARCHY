import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// Bluetooth content of the continuous glass sheet, with the on/off switch the
// part asked for. The switch follows the real adapter; omarchy-bluetooth-power
// moves the rfkill soft block so the choice persists across reboots (the same
// helper the first-party panel uses).
GlassSheet {
  id: root

  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property var devices: Bluetooth.devices ? Bluetooth.devices.values : []
  readonly property var connected: devices.filter(function(device) { return device.connected })

  property bool opened: false
  shown: opened ? 1 : 0

  function deviceLabel(device) {
    return device.name && device.name.length > 0 ? device.name : device.address
  }

  function toggleBluetooth() {
    if (!adapter) return
    Quickshell.execDetached(["omarchy-bluetooth-power", adapter.enabled ? "off" : "on"])
  }

  title: "Bluetooth"
  value: !adapter
    ? "sin adaptador"
    : (adapter.enabled
      ? (connected.length === 1 ? "1 dispositivo" : connected.length + " dispositivos")
      : "apagado")
  meter: adapter && adapter.enabled ? 1 : 0
  rows: {
    if (!adapter) return [{ label: "Sin adaptador Bluetooth", value: "" }]
    if (!adapter.enabled) return [{ label: "Bluetooth apagado", value: "encendé el interruptor" }]
    if (connected.length === 0) return [{ label: "Ningún dispositivo conectado", value: "" }]
    return connected.map(function(device, index) {
      return { label: deviceLabel(device), value: "conectado", active: index === 0 }
    })
  }
  footLeft: "omarchy-bluetooth-power"
  footRight: adapter && adapter.enabled ? "encendido" : "apagado"

  headerContent: ToggleSwitch {
    checked: !!root.adapter && root.adapter.enabled
    visible: !!root.adapter
    rounded: true
    foreground: root.foreground
    accent: root.accent
    onToggled: root.toggleBluetooth()
  }
}
