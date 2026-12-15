import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "file:///usr/share/omarchy/shell/plugins/panels/network/Model.js" as NetModel

// Network content of the continuous glass sheet. Same data sources as the
// first-party network panel: omarchy-network-status --verbose for the active
// route (ssid, ip, gateway, freq, bitrate, pings), omarchy-dns for the DNS
// provider, Quickshell.Networking for the live link and signal strength, and
// nmcli as the fallback when the connected network reports no strength.
GlassSheet {
  id: root

  property bool opened: false
  shown: opened ? 1 : 0
  property QtObject bar: null

  readonly property bool networkManagerAvailable: Networking.backend === NetworkBackendType.NetworkManager
  readonly property var networkDevices: Networking.devices ? Networking.devices.values : []
  readonly property var wifiDevice: findDevice(DeviceType.Wifi)
  readonly property var wifiNetworkObjects: wifiDevice && wifiDevice.networks ? wifiDevice.networks.values : []
  readonly property var connectedWifiNetwork: findConnectedWifiNetwork()

  readonly property string kind: {
    var wired = findDevice(DeviceType.Wired)
    if (wired && wired.connected) return "ethernet"
    if (connectedWifiNetwork) return "wifi"
    // An OWE transition-mode profile can be missing from AvailableConnections
    // while the device itself is still associated; trust the device then.
    if (wifiDevice && wifiDevice.connected) return "wifi"
    return "disconnected"
  }

  property var info: ({}) // iface, ip, prefix, gateway, type, ssid, freq, bitrate, router_ping_ms, internet_ping_ms
  property string dnsProvider: ""
  property int activeApSignal: -1

  readonly property int signalStrength: kind === "wifi"
    ? connectedSignalStrength(connectedWifiNetwork ? connectedWifiNetwork.signalStrength : 0, activeApSignal)
    : -1
  readonly property bool needsActiveApSignal: kind === "wifi"
    && !(connectedWifiNetwork && connectedWifiNetwork.signalStrength > 0)

  readonly property bool connectivityChecksEnabled: networkManagerAvailable
    && Networking.canCheckConnectivity && Networking.connectivityCheckEnabled
  readonly property string connectivity: connectivityState()
  readonly property string dnsEffective: dnsProvider !== "" ? dnsProvider : "DHCP"

  function findDevice(type) {
    var devices = networkDevices || []
    var fallback = null
    for (var i = 0; i < devices.length; i++) {
      var device = devices[i]
      if (!device || device.type !== type) continue
      if (device.connected) return device
      if (!fallback) fallback = device
    }
    return fallback
  }

  function findConnectedWifiNetwork() {
    var networks = wifiNetworkObjects || []
    for (var i = 0; i < networks.length; i++) {
      if (networks[i] && networks[i].connected) return networks[i]
    }
    return null
  }

  function connectedSignalStrength(networkStrength, fallbackSignal) {
    var strength = Math.round((networkStrength || 0) * 100)
    if (strength > 0) return strength
    return fallbackSignal > 0 ? fallbackSignal : 0
  }

  function connectivityState() {
    if (kind === "disconnected") return "none"
    if (!connectivityChecksEnabled) return "unknown"
    var state = Networking.connectivity
    if (state === NetworkConnectivity.Portal) return "portal"
    if (state === NetworkConnectivity.Limited) return "limited"
    if (state === NetworkConnectivity.Full) return "full"
    if (state === NetworkConnectivity.None) return "none"
    return "unknown"
  }

  function parseKeyValue(raw) {
    var next = {}
    var lines = String(raw || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i]
      if (!line) continue
      var idx = line.indexOf("\t")
      if (idx === -1) continue
      next[line.substring(0, idx)] = line.substring(idx + 1).trim()
    }
    return next
  }

  function parseActiveApSignal(raw) {
    var lines = String(raw || "").split(/\r?\n/)
    for (var i = 0; i < lines.length; i++) {
      var match = /^\*:(\d+)$/.exec(lines[i].trim())
      if (match) return parseInt(match[1], 10)
    }
    return -1
  }

  function formatBand(mhz) {
    var value = parseFloat(mhz)
    if (!value) return ""
    if (value >= 2400 && value < 2500) return "2.4 GHz"
    if (value >= 4900 && value < 5925) return "5 GHz"
    if (value >= 5925 && value < 7125) return "6 GHz"
    return ""
  }

  function formatPing(raw) {
    var value = parseFloat(raw)
    if (!isFinite(value) || value <= 0) return ""
    return (value >= 10 ? Math.round(value) : Math.round(value * 10) / 10) + " ms"
  }

  function connectionName() {
    if (kind === "wifi") {
      if (connectedWifiNetwork && connectedWifiNetwork.name) return connectedWifiNetwork.name
      if (info.ssid) return info.ssid
      return "Wi‑Fi"
    }
    if (kind === "ethernet") return info.iface || "Ethernet"
    return info.iface || "sin conexión"
  }

  function linkState() {
    if (kind === "disconnected") return "sin conexión"
    if (connectivity === "portal") return "portal cautivo"
    if (connectivity === "limited") return "acceso limitado"
    return "conectado"
  }

  function buildRows() {
    var rows = []
    rows.push({
      label: kind === "ethernet" ? "Ethernet" : (kind === "wifi" ? "Wi‑Fi" : "Interfaz"),
      value: connectionName(),
      active: kind !== "disconnected"
    })
    rows.push({ label: "IP", value: info.ip || "—" })
    rows.push({ label: "Puerta de enlace", value: info.gateway || "—" })
    rows.push({ label: "DNS", value: dnsEffective })
    return rows
  }

  title: "Red"
  value: linkState()
  meter: kind === "wifi" && signalStrength >= 0 ? Math.max(0, Math.min(1, signalStrength / 100)) : -1
  rows: buildRows()
  footLeft: {
    if (kind === "wifi" && signalStrength >= 0) {
      var band = formatBand(info.freq)
      return "señal " + signalStrength + " %" + (band !== "" ? " · " + band : "")
    }
    if (kind === "ethernet" && info.bitrate) return info.bitrate
    return info.iface || ""
  }
  footRight: {
    var ping = formatPing(info.internet_ping_ms)
    if (ping !== "") return "ping " + ping
    var router = formatPing(info.router_ping_ms)
    return router !== "" ? "router " + router : ""
  }

  // Wi-Fi on/off: the same switch the first-party panel has in its hero.
  function toggleWifi() {
    var network = findConnectedWifiNetwork()
    if (network && network.stateChanging) return
    Networking.wifiEnabled = !Networking.wifiEnabled
  }

  // Speed test: the same omarchy.speedtest panel the first-party network
  // widget summons, which takes over the screen — the sheet closes first.
  // A third-party bar widget's scoped shell API refuses to summon other
  // plugins (the host only allows calls to its own id), so this goes through
  // the shell's IPC like a user command would.
  function runSpeedTest() {
    var connection = ""
    if (kind === "wifi") connection = (connectedWifiNetwork && connectedWifiNetwork.name) || info.ssid || "Wi‑Fi"
    else if (kind === "ethernet") connection = "Ethernet"
    var payload = connection !== "" ? JSON.stringify({ connection: connection }) : "{}"
    root.closeRequested()
    Quickshell.execDetached(["omarchy-shell", "shell", "summon", "omarchy.speedtest", payload])
  }

  headerContent: ToggleSwitch {
    visible: !!root.wifiDevice || Networking.wifiEnabled
    checked: Networking.wifiEnabled
    rounded: true
    foreground: root.foreground
    accent: root.accent
    onToggled: root.toggleWifi()
  }

  // Available networks: connected first, then known, then by signal.
  Text {
    visible: root.wifiNetworks.length > 0 && Networking.wifiEnabled
    textFormat: Text.PlainText
    text: "Redes disponibles"
    color: root.dim
    font.family: "monospace"
    font.pixelSize: Style.space(9)
    font.letterSpacing: 0.5
    font.capitalization: Font.AllUppercase
  }

  ListView {
    id: wifiList
    visible: root.wifiNetworks.length > 0 && Networking.wifiEnabled
    width: parent.width
    implicitHeight: Math.min(contentHeight, 5 * 28)
    height: implicitHeight
    interactive: contentHeight > height
    clip: true
    spacing: 0
    model: root.wifiRows

    delegate: Rectangle {
      id: wifiRow
      required property var modelData
      readonly property bool current: !!modelData.connected
      readonly property bool pending: root.pendingSsid === modelData.ssid
      readonly property bool locked: !current && root.requiresCredentials(modelData.security) && !modelData.known
      width: wifiList.width
      height: 28
      radius: height / 2
      color: current ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.13) : "transparent"
      border.width: current ? 1 : 0
      border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.42)

      Text {
        id: wifiGlyph
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        text: NetModel.wifiIconFor(wifiRow.modelData.signal)
        color: wifiRow.current ? root.accent : root.foreground
        font.family: Style.font.family
        font.pixelSize: Style.space(12)
      }
      Text {
        textFormat: Text.PlainText
        anchors.left: wifiGlyph.right
        anchors.leftMargin: 8
        anchors.right: wifiState.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: wifiRow.modelData.ssid
        elide: Text.ElideRight
        color: wifiRow.current ? root.accent : root.foreground
        font.family: Style.font.family
        font.pixelSize: Style.space(12)
      }
      Text {
        id: wifiState
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        text: wifiRow.pending ? "conectando…" : wifiRow.current ? "conectada" : (wifiRow.locked ? "󰌾" : "")
        color: root.dim
        font.family: "monospace"
        font.pixelSize: Style.space(10)
      }
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.connectRow(wifiRow.modelData)
      }
    }
  }

  // Passphrase prompt for a network the machine does not know yet.
  Column {
    visible: root.passwordSsid !== ""
    width: parent.width
    spacing: 6

    Text {
      textFormat: Text.PlainText
      text: "Contraseña para " + root.passwordSsid
      color: root.foreground
      font.family: Style.font.family
      font.pixelSize: Style.space(11)
    }
    Rectangle {
      width: parent.width
      height: 30
      radius: 12
      color: "transparent"
      border.width: 1
      border.color: root.hairline

      TextInput {
        id: wifiPasswordInput
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        verticalAlignment: TextInput.AlignVCenter
        echoMode: TextInput.Password
        color: root.foreground
        selectionColor: root.accent
        selectedTextColor: root.sheetBase
        font.family: Style.font.family
        font.pixelSize: Style.space(12)
        selectByMouse: true
        onTextChanged: root.passwordText = text
        Keys.onReturnPressed: root.submitPassword()
        Keys.onEnterPressed: root.submitPassword()
      }
    }
    Row {
      spacing: 6
      Rectangle {
        width: wifiConnectLabel.implicitWidth + 24
        height: 24
        radius: 12
        color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
        border.width: 1
        border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.42)
        Text {
          id: wifiConnectLabel
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: "Conectar"
          color: root.accent
          font.family: Style.font.family
          font.pixelSize: Style.space(10)
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.submitPassword()
        }
      }
      Rectangle {
        width: wifiCancelLabel.implicitWidth + 24
        height: 24
        radius: 12
        color: "transparent"
        border.width: 1
        border.color: root.hairline
        Text {
          id: wifiCancelLabel
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: "Cancelar"
          color: root.dim
          font.family: Style.font.family
          font.pixelSize: Style.space(10)
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: { root.passwordSsid = ""; root.passwordText = "" }
        }
      }
    }
  }

  Item {
    width: parent.width
    height: 28

    Rectangle {
      anchors.fill: parent
      radius: height / 2
      color: "transparent"
      border.width: 1
      border.color: root.hairline
    }
    Text {
      textFormat: Text.PlainText
      anchors.left: parent.left
      anchors.leftMargin: 10
      anchors.verticalCenter: parent.verticalCenter
      text: "Prueba de velocidad"
      color: root.foreground
      font.family: Style.font.family
      font.pixelSize: Style.space(12)
    }
    Text {
      textFormat: Text.PlainText
      anchors.right: parent.right
      anchors.rightMargin: 10
      anchors.verticalCenter: parent.verticalCenter
      text: "medir"
      color: root.accent
      font.family: "monospace"
      font.pixelSize: Style.space(10)
    }
    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: root.runSpeedTest()
    }
  }

  function refresh() {
    if (!detailsProc.running) detailsProc.running = true
    if (!dnsProc.running) dnsProc.running = true
    if (connectivityChecksEnabled && kind !== "disconnected") Networking.checkConnectivity()
  }

  // ---- nearby networks: the same listing the first-party panel builds ----
  property var wifiNetworks: []
  property var scannerDevice: null
  property string pendingSsid: ""
  property string passwordSsid: ""
  property string passwordText: ""

  readonly property var wifiRows: NetModel.sortWifiRows(wifiNetworks)

  function setScannerEnabled(enabled) {
    var nextDevice = opened ? wifiDevice : null
    if (scannerDevice && scannerDevice !== nextDevice) scannerDevice.scannerEnabled = false
    scannerDevice = nextDevice
    if (scannerDevice) scannerDevice.scannerEnabled = enabled
  }

  function networkForSsid(ssid) {
    var list = wifiNetworkObjects || []
    for (var i = 0; i < list.length; i++)
      if (list[i] && list[i].name === ssid) return list[i]
    return null
  }

  function syncWifiNetworks() {
    var nets = []
    var list = wifiNetworkObjects || []
    for (var i = 0; i < list.length; i++) {
      var row = NetModel.wifiRow(list[i])
      if (row && row.ssid !== "") nets.push(row)
    }
    wifiNetworks = NetModel.sortWifiRows(nets)
    if (pendingSsid !== "") {
      var target = networkForSsid(pendingSsid)
      if (!target || target.connected || !target.stateChanging) pendingSsid = ""
    }
  }

  function requiresCredentials(security) {
    return NetModel.requiresCredentials(security, WifiSecurityType.Open, WifiSecurityType.Owe)
  }

  function connectRow(row) {
    var network = networkForSsid(row.ssid)
    if (!network) return
    if (network.connected) { network.disconnect(); return }
    if (requiresCredentials(network.security) && !network.known) {
      passwordSsid = row.ssid
      passwordText = ""
      return
    }
    pendingSsid = row.ssid
    network.connect()
  }

  function submitPassword() {
    var network = networkForSsid(passwordSsid)
    if (!network || passwordText === "") return
    pendingSsid = passwordSsid
    network.connectWithPsk(passwordText)
    passwordSsid = ""
    passwordText = ""
  }

  onWifiNetworkObjectsChanged: syncWifiNetworks()
  onWifiDeviceChanged: { if (opened) setScannerEnabled(true); syncWifiNetworks() }
  onOpenedChanged: {
    if (opened) {
      refresh()
      setScannerEnabled(true)
      syncWifiNetworks()
    } else {
      setScannerEnabled(false)
      passwordSsid = ""
      passwordText = ""
      pendingSsid = ""
    }
  }
  Component.onDestruction: if (scannerDevice) scannerDevice.scannerEnabled = false

  Process {
    id: detailsProc
    command: ["omarchy-network-status", "--verbose"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.info = root.parseKeyValue(text)
    }
  }

  Process {
    id: dnsProc
    command: ["omarchy-dns"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.dnsProvider = String(text || "").trim()
    }
  }

  Process {
    id: activeApSignalProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.activeApSignal = root.parseActiveApSignal(text)
    }
  }

  Timer {
    id: detailsPoll
    interval: 1500
    repeat: true
    running: root.opened
    onTriggered: if (!detailsProc.running) detailsProc.running = true
  }

  Timer {
    id: dnsPoll
    interval: 4000
    repeat: true
    running: root.opened
    onTriggered: if (!dnsProc.running) dnsProc.running = true
  }

  Timer {
    id: activeApSignalPoll
    interval: 5000
    repeat: true
    triggeredOnStart: true
    running: root.opened && root.needsActiveApSignal
    onTriggered: {
      if (activeApSignalProc.running) return
      activeApSignalProc.command = ["nmcli", "-t", "-f", "IN-USE,SIGNAL", "device", "wifi", "list",
        "ifname", root.wifiDevice ? root.wifiDevice.name : "", "--rescan", "no"]
      activeApSignalProc.running = true
    }
  }
}
