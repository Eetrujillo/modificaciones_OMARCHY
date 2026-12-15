import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// Bluetooth content of the continuous glass sheet. Same sources and commands
// as the first-party panel: Quickshell.Bluetooth for the adapter and devices,
// omarchy-bluetooth-power for the on/off switch (rfkill, so it persists) and
// omarchy-bluetooth-device to pair, connect, disconnect and forget. Rows are
// primitive snapshots, never live BluetoothDevice objects.
GlassSheet {
  id: root

  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property var devices: Bluetooth.devices ? Bluetooth.devices.values : []

  property bool opened: false
  shown: opened ? 1 : 0

  property var deviceRows: ({ connected: [], known: [], discovered: [] })
  property string pendingAddress: ""
  property string pendingAction: ""

  readonly property int connectedCount: deviceRows.connected.length
  readonly property bool discovering: !!adapter && adapter.enabled

  function deviceLabel(device) {
    return device.name && device.name.length > 0 ? device.name : device.address
  }

  function toggleBluetooth() {
    if (!adapter) return
    Quickshell.execDetached(["omarchy-bluetooth-power", adapter.enabled ? "off" : "on"])
  }

  function cleanName(value) {
    var name = String(value || "")
    if (name === "") return ""
    if (/^([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$/.test(name)) return ""
    if (/^[0-9a-f]{8}-[0-9a-f]{4}-/i.test(name)) return ""
    return name
  }
  function hasHumanName(device) {
    return cleanName(device && device.name) !== "" || cleanName(device && device.deviceName) !== ""
  }
  function rowName(device) {
    var name = cleanName(device && device.name)
    if (name !== "") return name
    name = cleanName(device && device.deviceName)
    if (name !== "") return name
    return device && device.address ? String(device.address) : "Dispositivo"
  }

  function snapshotDevices() {
    var connected = []
    var known = []
    var discovered = []
    var settled = false
    for (var i = 0; i < devices.length; i++) {
      var device = devices[i]
      if (!device || !hasHumanName(device)) continue
      var row = {
        address: device.address || "",
        name: rowName(device),
        connected: !!device.connected,
        known: !!(device.paired || device.bonded || device.trusted),
        batteryAvailable: !!device.batteryAvailable,
        battery: device.battery !== undefined ? device.battery : 0,
        pairing: !!device.pairing
      }
      if (row.address !== "" && row.address === pendingAddress) {
        if ((pendingAction === "connect" || pendingAction === "pair") && row.connected) settled = true
        if (pendingAction === "disconnect" && !row.connected) settled = true
      }
      if (row.connected) connected.push(row)
      else if (row.known) known.push(row)
      else discovered.push(row)
    }
    if (pendingAddress !== "" && pendingAction === "forget") {
      var stillThere = connected.concat(known, discovered).some(function (r) { return r.address === pendingAddress && r.known })
      if (!stillThere) settled = true
    }
    if (settled) {
      pendingAddress = ""
      pendingAction = ""
      pendingTimer.stop()
    }
    deviceRows = { connected: connected, known: known, discovered: discovered }
  }

  function actionText(row) {
    if (row.address === pendingAddress && pendingAction !== "") {
      if (pendingAction === "pair" || pendingAction === "connect") return "conectando…"
      if (pendingAction === "disconnect") return "desconectando…"
      return "olvidando…"
    }
    if (row.connected) {
      return row.batteryAvailable ? Math.round(row.battery * 100) + " %" : "conectado"
    }
    if (row.pairing) return "emparejando…"
    return ""
  }

  function runAction(row, action) {
    if (!row || !row.address) return
    pendingAddress = row.address
    pendingAction = action
    pendingTimer.restart()
    Quickshell.execDetached(["omarchy-bluetooth-device", action, row.address])
  }
  function clickRow(row) {
    if (row.connected) runAction(row, "disconnect")
    else if (row.known) runAction(row, "connect")
    else runAction(row, "pair")
  }

  onDevicesChanged: snapshotDevices()
  onAdapterChanged: syncDiscovery()
  onOpenedChanged: {
    if (opened) snapshotDevices()
    syncDiscovery()
  }
  function syncDiscovery() {
    if (!adapter) return
    if (opened && adapter.enabled) {
      if (!adapter.discovering) adapter.discovering = true
    } else if (adapter.discovering) {
      adapter.discovering = false
    }
  }
  Connections {
    target: root.adapter
    function onEnabledChanged() { root.syncDiscovery() }
  }

  Timer {
    id: pendingTimer
    interval: 12000
    repeat: false
    onTriggered: {
      root.pendingAddress = ""
      root.pendingAction = ""
      root.snapshotDevices()
    }
  }
  Timer {
    interval: 4000
    repeat: true
    running: root.opened && root.adapter !== null && root.adapter.enabled && !root.adapter.discovering
    onTriggered: if (root.adapter && !root.adapter.discovering) root.adapter.discovering = true
  }

  title: "Bluetooth"
  value: !adapter
    ? "sin adaptador"
    : (adapter.enabled
      ? (connectedCount === 1 ? "1 dispositivo" : connectedCount + " dispositivos")
      : "apagado")
  meter: adapter && adapter.enabled ? 1 : 0
  rows: []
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

  // Device list: connected, then known (paired), then discovered while scanning.
  component DeviceSection: Item {
    id: section
    property string label: ""
    property var rows: []
    width: parent ? parent.width : 0
    visible: rows.length > 0
    implicitHeight: visible ? sectionCol.implicitHeight : 0

    Column {
      id: sectionCol
      width: parent.width
      spacing: 0

      Text {
        textFormat: Text.PlainText
        width: parent.width
        height: 20
        verticalAlignment: Text.AlignBottom
        text: section.label
        color: root.dim
        font.family: "monospace"
        font.pixelSize: Style.space(9)
        font.letterSpacing: 0.5
        font.capitalization: Font.AllUppercase
      }

      Repeater {
        model: section.rows
        delegate: Rectangle {
          id: deviceRow
          required property var modelData
          width: section.width
          height: 28
          radius: height / 2
          color: modelData.connected ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.13) : "transparent"
          border.width: modelData.connected ? 1 : 0
          border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.42)

          Text {
            id: deviceGlyph
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: deviceRow.modelData.connected ? "󰂱" : (deviceRow.modelData.known ? "󰂯" : "󰥔")
            color: deviceRow.modelData.connected ? root.accent : root.foreground
            font.family: Style.font.family
            font.pixelSize: Style.space(12)
          }
          Text {
            textFormat: Text.PlainText
            anchors.left: deviceGlyph.right
            anchors.leftMargin: 8
            anchors.right: deviceState.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: deviceRow.modelData.name
            elide: Text.ElideRight
            color: deviceRow.modelData.connected ? root.accent : root.foreground
            font.family: Style.font.family
            font.pixelSize: Style.space(12)
          }
          Text {
            id: deviceState
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: root.actionText(deviceRow.modelData)
            color: root.dim
            font.family: "monospace"
            font.pixelSize: Style.space(10)
          }
          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function (mouse) {
              if (mouse.button === Qt.RightButton) {
                if (deviceRow.modelData.known && !deviceRow.modelData.connected)
                  root.runAction(deviceRow.modelData, "forget")
                return
              }
              root.clickRow(deviceRow.modelData)
            }
          }
        }
      }
    }
  }

  DeviceSection { label: "Conectados"; rows: root.deviceRows.connected }
  DeviceSection { label: "Conocidos"; rows: root.deviceRows.known }
  DeviceSection {
    label: "Disponibles"
    rows: root.adapter && root.adapter.enabled ? root.deviceRows.discovered : []
  }

  // Empty states
  Text {
    visible: root.adapter !== null && root.adapter.enabled
      && root.deviceRows.connected.length === 0
      && root.deviceRows.known.length === 0
      && root.deviceRows.discovered.length === 0
    width: parent.width
    text: "Buscando dispositivos…"
    color: root.dim
    font.family: Style.font.family
    font.pixelSize: Style.space(11)
  }
  Text {
    visible: !root.adapter || !root.adapter.enabled
    width: parent.width
    text: !root.adapter ? "Sin adaptador Bluetooth" : "Bluetooth apagado"
    color: root.dim
    font.family: Style.font.family
    font.pixelSize: Style.space(11)
  }
}
