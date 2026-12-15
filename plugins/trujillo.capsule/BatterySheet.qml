import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// Battery content of the continuous glass sheet — the direction's own energy
// design (artboard 04): a segmented cell with a charging sheen and the big
// percentage inside it, the power-profile pills, and two stat tiles. Same
// data and actions as the first-party power panel: omarchy-battery-status
// --shell for percentage, state, rate, size, time and cycles;
// omarchy-powerprofiles-list --active-state for the profiles;
// omarchy-powerprofiles-set to switch one.
GlassSheet {
  id: root

  property bool opened: false
  shown: opened ? 1 : 0
  property QtObject bar: null

  property var batteryInfo: ({}) // percentage, state, rate, size, time, cycles, threshold
  property var profiles: []

  readonly property int percentage: {
    var raw = String(batteryInfo.percentage || "").replace(/[^0-9.]/g, "")
    var value = parseFloat(raw)
    return isFinite(value) ? Math.round(value) : -1
  }
  readonly property string stateRaw: String(batteryInfo.state || "")
  // Anchored: "discharging" contains "charg", so a loose test read a
  // discharging battery as charging and flipped the header state.
  readonly property bool charging: /^charg/i.test(stateRaw)
  readonly property bool discharging: /^discharg/i.test(stateRaw)
  readonly property bool full: /full/i.test(stateRaw)
  readonly property real fraction: percentage >= 0 ? Math.max(0, Math.min(1, percentage / 100)) : 0
  readonly property string rate: String(batteryInfo.rate || "")
  readonly property string size: String(batteryInfo.size || "")
  readonly property string cycles: String(batteryInfo.cycles || "")
  readonly property string time: String(batteryInfo.time || "")
  readonly property string stateLabel: full ? "Completa"
    : charging ? "Cargando"
    : discharging ? "Descargando"
    : "Batería"
  readonly property string headerState: rate !== "" ? stateLabel + " · " + rate : stateLabel
  readonly property string activeProfile: {
    for (var i = 0; i < profiles.length; i++)
      if (profiles[i].active) return profiles[i].name
    return ""
  }
  readonly property string profileLabel: profileName(activeProfile)
  readonly property string timeLabel: discharging ? "Descarga estimada" : "Carga completa"

  function profileName(name) {
    var labels = { "power-saver": "Ahorro", "balanced": "Balanceado", "performance": "Rendimiento" }
    if (labels[name]) return labels[name]
    if (!name) return "—"
    return name.charAt(0).toUpperCase() + name.slice(1)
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

  function parseProfiles(raw) {
    var list = []
    var lines = String(raw || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var parts = lines[i].trim().split(/\s+/)
      if (parts.length < 2) continue
      list.push({ name: parts[0], active: parts[1] === "1" })
    }
    return list
  }

  function refresh() {
    if (!batteryProc.running) batteryProc.running = true
    if (!profilesProc.running) profilesProc.running = true
  }

  function setProfile(name) {
    if (!name || actionProc.running) return
    actionProc.command = ["omarchy-powerprofiles-set", discharging ? "battery" : "ac", name]
    actionProc.running = true
  }

  title: "Batería"
  value: ""
  meter: -1
  rows: []
  footLeft: {
    var parts = []
    if (size !== "") parts.push(size)
    if (cycles !== "") parts.push(cycles + " ciclos")
    return parts.join(" · ")
  }
  footRight: activeProfile !== "" ? "perfil " + profileLabel.toLowerCase() : ""

  headerContent: Text {
    textFormat: Text.PlainText
    text: root.headerState
    color: root.critical ? root.urgent : root.accent
    font.family: "monospace"
    font.pixelSize: Style.space(10)
  }

  Component.onCompleted: refresh()
  onOpenedChanged: if (opened) refresh()

  Process {
    id: batteryProc
    command: ["omarchy-battery-status", "--shell"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.batteryInfo = root.parseKeyValue(text)
    }
  }
  Process {
    id: profilesProc
    command: ["omarchy-powerprofiles-list", "--active-state"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.profiles = root.parseProfiles(text)
    }
  }
  Process {
    id: actionProc
    onExited: root.refresh()
  }
  Timer {
    interval: 5000
    repeat: true
    running: root.opened
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  readonly property color activePill: Qt.rgba(accent.r, accent.g, accent.b, 0.13)
  readonly property color activeEdge: Qt.rgba(accent.r, accent.g, accent.b, 0.42)
  readonly property color tileBase: Qt.rgba(sheetBase.r, sheetBase.g, sheetBase.b, 0.50)

  // Segment ticks of the cell, drawn every tenth of its inner width.
  component CellTick: Rectangle {
    property int index: 0
    width: 2
    color: Qt.rgba(0.055, 0.055, 0.078, 0.85)
  }

  component StatTile: Rectangle {
    id: tile
    property string label: ""
    property string value: ""
    width: (parent.width - 6) / 2
    height: 52
    radius: 12
    color: root.tileBase
    border.width: 1
    border.color: root.hairline

    Text {
      textFormat: Text.PlainText
      anchors.left: parent.left
      anchors.leftMargin: 10
      anchors.top: parent.top
      anchors.topMargin: 9
      text: tile.label
      color: root.dim
      font.family: "monospace"
      font.pixelSize: Style.space(9)
      font.letterSpacing: 0.5
      font.capitalization: Font.AllUppercase
    }
    Text {
      textFormat: Text.PlainText
      anchors.left: parent.left
      anchors.leftMargin: 10
      anchors.right: parent.right
      anchors.rightMargin: 10
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 9
      text: tile.value !== "" ? tile.value : "—"
      elide: Text.ElideRight
      color: root.foreground
      font.family: Style.font.family
      font.pixelSize: Style.space(12)
    }
  }

  Column {
    width: parent.width
    spacing: 10

    // The cell: segmented fill, charging sheen, big percentage inside.
    Rectangle {
      id: cell
      width: parent.width
      height: 64
      radius: 16
      clip: true
      color: Qt.rgba(sheetBase.r, sheetBase.g, sheetBase.b, 0.40)
      border.width: 1
      border.color: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.22)

      Rectangle {
        id: cellFill
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: 3
        anchors.topMargin: 3
        anchors.bottomMargin: 3
        radius: 13
        color: root.critical
          ? Qt.rgba(root.urgent.r, root.urgent.g, root.urgent.b, 0.50)
          : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.50)
        width: (cell.width - 6) * root.fraction

        Behavior on width {
          NumberAnimation { duration: Style.duration(320); easing.type: Easing.OutCubic }
        }
      }

      Repeater {
        model: 9
        delegate: CellTick {
          required property int index
          x: 3 + (cell.width - 6) * ((index + 1) / 10)
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          anchors.topMargin: 3
          anchors.bottomMargin: 3
        }
      }

      // Energy flowing in while charging; off when critical or reduced motion.
      Rectangle {
        id: cellFlow
        visible: root.charging && !root.critical && !Style.reduceMotion
        width: cell.width * 0.45
        height: cell.height
        color: "transparent"
        x: -width
        opacity: 0.9
        gradient: Gradient {
          GradientStop { position: 0; color: "transparent" }
          GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.16) }
          GradientStop { position: 1; color: "transparent" }
        }
        SequentialAnimation on x {
          running: cellFlow.visible
          loops: Animation.Infinite
          NumberAnimation {
            from: -cellFlow.width
            to: cell.width
            duration: 1400
            easing.type: Easing.Linear
          }
        }
      }

      Text {
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: root.percentage >= 0 ? root.percentage + " %" : "—"
        color: root.foreground
        font.family: "monospace"
        font.pixelSize: Style.space(24)
        font.weight: Font.DemiBold
      }
    }

    // Power profiles as pills: the same picker the first-party panel offers.
    Flow {
      width: parent.width
      spacing: 6
      visible: root.profiles.length > 0

      Repeater {
        model: root.profiles
        delegate: Rectangle {
          id: pill
          required property var modelData
          readonly property bool on: !!modelData.active
          width: pillText.implicitWidth + 20
          height: 24
          radius: 12
          color: on ? root.activePill : "transparent"
          border.width: 1
          border.color: on ? root.activeEdge : root.hairline

          Text {
            id: pillText
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: root.profileName(pill.modelData.name)
            color: pill.on ? root.accent : root.dim
            font.family: Style.font.family
            font.pixelSize: Style.space(10)
          }
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.setProfile(pill.modelData.name)
          }
        }
      }
    }

    // Two stat tiles, as on the artboard: profile and remaining time.
    Row {
      width: parent.width
      spacing: 6

      StatTile {
        label: "Perfil"
        value: root.profileLabel
      }
      StatTile {
        label: root.timeLabel
        value: root.time
      }
    }
  }
}
