import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// Bar host of the "capsule dark" direction: the four system states live in one
// dark glass capsule with a sliding indicator, and each one opens the same
// continuous glass sheet with its module's content (GlassSheet + one sheet per
// module). The critical state — battery under 15 % or no network — turns the
// capsule border and the sheet hairline amber and pulses it.
Panel {
  id: root
  moduleName: "trujillo.capsule"
  ipcTarget: "trujillo.capsule"

  property string activeModule: "batt"
  readonly property var moduleKeys: ["bt", "net", "audio", "batt"]

  implicitWidth: 114
  implicitHeight: 24

  readonly property color foreground: bar ? bar.barForeground : Commons.Color.foreground
  readonly property color accent: Commons.Color.accent
  readonly property color urgent: Commons.Color.urgent

  readonly property color glassTop: Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.62)
  readonly property color glassBottom: {
    var dark = Qt.darker(Commons.Color.background, 1.35)
    return Qt.rgba(dark.r, dark.g, dark.b, 0.78)
  }

  // ---- bluetooth ----
  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property var connectedDevices: Bluetooth.devices
    ? Bluetooth.devices.values.filter(function(device) { return device.connected })
    : []
  function toggleBluetooth() {
    if (!adapter) return
    Quickshell.execDetached(["omarchy-bluetooth-power", adapter.enabled ? "off" : "on"])
  }

  // ---- network ----
  readonly property var networkDevices: Networking.devices ? Networking.devices.values : []
  function findDevice(type) {
    var fallback = null
    for (var i = 0; i < networkDevices.length; i++) {
      var device = networkDevices[i]
      if (!device || device.type !== type) continue
      if (device.connected) return device
      if (!fallback) fallback = device
    }
    return fallback
  }
  readonly property var wifiDevice: findDevice(DeviceType.Wifi)
  readonly property var connectedWifi: {
    var list = wifiDevice && wifiDevice.networks ? wifiDevice.networks.values : []
    for (var i = 0; i < list.length; i++)
      if (list[i] && list[i].connected) return list[i]
    return null
  }
  readonly property string netKind: {
    var wired = findDevice(DeviceType.Wired)
    if (wired && wired.connected) return "ethernet"
    if (connectedWifi) return "wifi"
    if (wifiDevice && wifiDevice.connected) return "wifi"
    return "disconnected"
  }
  readonly property int netSignal: connectedWifi && connectedWifi.signalStrength > 0
    ? Math.round(connectedWifi.signalStrength * 100) : 0

  // ---- audio ----
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property bool audioMuted: !!(sink && sink.audio && sink.audio.muted)
  readonly property real audioVolume: sink && sink.audio ? sink.audio.volume : 0

  // ---- battery ----
  property var batteryInfo: ({})
  readonly property int batteryPercent: {
    var raw = String(batteryInfo.percentage || "").replace(/[^0-9.]/g, "")
    var value = parseFloat(raw)
    return isFinite(value) ? Math.round(value) : -1
  }
  readonly property bool batteryCharging: /^charg/i.test(String(batteryInfo.state || ""))

  readonly property bool critical: (batteryPercent >= 0 && batteryPercent < 15) || netKind === "disconnected"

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

  function wifiGlyph(strength) {
    var icons = ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"]
    var idx = Math.max(0, Math.min(4, Math.ceil(strength / 20) - 1))
    return icons[idx]
  }
  function batteryGlyph() {
    var chargingIcons = ["󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"]
    var defaultIcons = ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
    if (batteryPercent < 0) return "󰂑"
    var index = Math.max(0, Math.min(9, Math.floor(batteryPercent / 10)))
    if (/full/i.test(String(batteryInfo.state || ""))) return "󰂅"
    return batteryCharging ? chargingIcons[index] : defaultIcons[index]
  }
  function glyphFor(key) {
    if (key === "bt") return !adapter || !adapter.enabled ? "󰂲" : (connectedDevices.length > 0 ? "󰂱" : "󰂯")
    if (key === "net") {
      if (netKind === "ethernet") return "󰈀"
      if (netKind === "wifi") return wifiGlyph(netSignal)
      return "󰤮"
    }
    if (key === "audio") {
      if (!sink || audioMuted) return "󰝟"
      if (audioVolume <= 0) return "󰕿"
      return audioVolume < 0.5 ? "󰖀" : "󰕾"
    }
    return batteryGlyph()
  }
  function dimFor(key) {
    if (key === "bt") return !adapter || !adapter.enabled
    if (key === "net") return netKind === "disconnected"
    if (key === "audio") return audioMuted
    return false
  }

  function openModule(key) {
    if (root.opened && root.activeModule === key) {
      root.close()
      return
    }
    root.activeModule = key
    root.open()
  }
  function quickAction(key) {
    if (key === "bt") toggleBluetooth()
    else if (key === "audio") {
      if (sink && sink.audio) sink.audio.muted = !sink.audio.muted
    }
  }

  function refreshBattery() {
    if (!panelBatteryProc.running) panelBatteryProc.running = true
  }
  Component.onCompleted: refreshBattery()

  Process {
    id: panelBatteryProc
    command: ["omarchy-battery-status", "--shell"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.batteryInfo = root.parseKeyValue(text)
    }
  }
  Timer {
    interval: 5000
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refreshBattery()
  }

  Item {
    id: capsule
    anchors.fill: parent

    Rectangle {
      id: capsuleBg
      anchors.fill: parent
      radius: height / 2
      gradient: Gradient {
        GradientStop { position: 0; color: root.glassTop }
        GradientStop { position: 1; color: root.glassBottom }
      }
      border.width: 1
      border.color: root.critical
        ? Qt.rgba(root.urgent.r, root.urgent.g, root.urgent.b, 0.55)
        : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.16)
    }

    Rectangle {
      id: criticalRing
      anchors.fill: capsuleBg
      anchors.margins: -2
      radius: height / 2
      color: "transparent"
      border.width: 1
      border.color: root.urgent
      visible: root.critical
      opacity: 0
      SequentialAnimation on opacity {
        running: root.critical && !Style.reduceMotion
        loops: Animation.Infinite
        NumberAnimation { from: 0.12; to: 0.55; duration: 1200; easing.type: Easing.InOutSine }
        NumberAnimation { from: 0.55; to: 0.12; duration: 1200; easing.type: Easing.InOutSine }
      }
    }

    Rectangle {
      id: indicator
      x: 3 + Math.max(0, root.moduleKeys.indexOf(root.activeModule)) * 27
      y: 1
      width: 27
      height: capsule.height - 2
      radius: height / 2
      color: root.critical
        ? Qt.rgba(root.urgent.r, root.urgent.g, root.urgent.b, 0.14)
        : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
      border.width: 1
      border.color: root.critical
        ? Qt.rgba(root.urgent.r, root.urgent.g, root.urgent.b, 0.60)
        : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.55)

      Behavior on x {
        NumberAnimation {
          duration: Style.duration(180)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }
    }

    Repeater {
      model: root.moduleKeys
      delegate: Item {
        id: slot
        required property string modelData
        required property int index
        readonly property bool active: root.activeModule === modelData
        x: 3 + index * 27
        width: 27
        height: capsule.height

        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: root.glyphFor(slot.modelData)
          color: slot.active
            ? (root.critical ? root.urgent : root.accent)
            : root.foreground
          opacity: root.dimFor(slot.modelData) && !slot.active ? 0.45 : 1.0
          font.family: Style.font.family
          font.pixelSize: Style.space(13)
        }
        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          cursorShape: Qt.PointingHandCursor
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) root.quickAction(slot.modelData)
            else root.openModule(slot.modelData)
          }
        }
      }
    }
  }

  PopupWindow {
    id: sheetWindow
    visible: root.opened || (sheetLoader.item && sheetLoader.item.shown > 0)
    color: "transparent"
    implicitWidth: sheetLoader.item ? sheetLoader.item.implicitWidth : 300
    implicitHeight: sheetLoader.item ? sheetLoader.item.implicitHeight : 0
    mask: Region { item: sheetLoader.item }

    Loader {
      id: sheetLoader
      anchors.fill: parent
      sourceComponent: root.activeModule === "bt" ? btComponent
        : root.activeModule === "net" ? netComponent
        : root.activeModule === "audio" ? audioComponent
        : battComponent

      onLoaded: {
        item.opened = Qt.binding(function() { return root.opened })
        item.critical = Qt.binding(function() { return root.critical })
        if ("bar" in item) item.bar = root.bar
        try { item.closeRequested.connect(root.close) } catch (e) {}
      }
    }

    anchor {
      id: popupAnchor
      window: capsule.QsWindow.window
      adjustment: PopupAdjustment.Slide
      edges: Edges.Top | Edges.Left
      gravity: Edges.Bottom | Edges.Right
      rect.width: 1
      rect.height: 1

      onAnchoring: {
        var win = capsule.QsWindow.window
        if (!win || !root.bar) return
        var barThickness = typeof root.bar.barSizeFor === "function" && win.screen
          ? root.bar.barSizeFor(win.screen.name)
          : root.bar.barSize
        // Right edge flush with the capsule, sheet starting right under the bar.
        var point = win.contentItem.mapFromItem(capsule, 0, barThickness)
        popupAnchor.rect.x = Math.round(Math.max(4, Math.min(point.x + capsule.width - sheetWindow.implicitWidth, win.width - sheetWindow.implicitWidth - 4)))
        popupAnchor.rect.y = Math.round(point.y)
      }
    }
  }

  Component { id: btComponent; BluetoothSheet { } }
  Component { id: netComponent; NetworkSheet { } }
  Component { id: audioComponent; AudioSheet { } }
  Component { id: battComponent; BatterySheet { } }

  HyprlandFocusGrab {
    active: root.opened
    windows: {
      var win = capsule.QsWindow.window
      return win ? [sheetWindow, win] : [sheetWindow]
    }
    onCleared: root.close()
  }
}
