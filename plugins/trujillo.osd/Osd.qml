import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "OsdModel.js" as OsdModel

// OSD in the "Arco anular" direction of the capsule dark language: a 152 px
// glass disc with a progress arc around it (icon and value centred, label
// below), and a 56 px glass pill when there is no progress (media). Same data
// and IPC as the built-in omarchy.osd: icon, message, iconKey, value,
// maxValue, hasProgress, duration; ShellIpc target "osd".
Item {
  id: root

  property bool opened: false
  property string icon: ""
  property string message: ""
  property string iconKey: ""
  property int value: 0
  property int maxValue: 100
  property bool hasProgress: true
  property int duration: 1200

  readonly property bool mediaOsd: iconKey.indexOf("media") === 0 || iconKey.indexOf("player") === 0
  readonly property bool muted: {
    var k = iconKey
    return k === "muted" || k === "mute" || k === "volume-muted" || k === "volume-mute"
  }
  readonly property real fraction: Math.max(0, Math.min(1, maxValue > 0 ? value / maxValue : 0))
  readonly property string valueText: Commons.I18n.formatNumber(Math.round(100 * fraction)) + " %"

  // The OSD payload carries no title, so the label under the disc comes from
  // the icon key the model already resolved (same names iconFor() uses).
  readonly property string label: {
    var k = iconKey
    if (k.indexOf("volume") === 0 || k === "muted" || k === "mute") return "Volumen"
    if (k.indexOf("bright") === 0) return "Brillo"
    if (k.indexOf("mic") === 0) return "Micrófono"
    if (k.indexOf("batt") === 0) return "Batería"
    return ""
  }

  // Capsule dark tokens (design/system.md): background, foreground and accent
  // from the theme; the alphas are the direction's glass values.
  readonly property color foreground: Commons.Color.foreground
  readonly property color accent: Commons.Color.accent
  readonly property color glassTop: Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.90)
  readonly property color glassBottom: {
    var dark = Qt.darker(Commons.Color.background, 1.35)
    return Qt.rgba(dark.r, dark.g, dark.b, 0.96)
  }
  readonly property color hairline: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.16)
  readonly property color highlight: Qt.rgba(1, 1, 1, 0.055)
  readonly property color dim: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.55)

  readonly property int discSize: Style.space(152)
  readonly property int arcRadius: Style.space(68)
  readonly property int ringCenter: discSize / 2
  readonly property int arcWidth: 4

  function iconFor(name, percent) {
    return OsdModel.iconFor(name, percent)
  }

  function show(iconName, rawMessage, rawValue, rawMax, rawProgressText, rawDuration) {
    var next = OsdModel.stateForShow(iconName, rawMessage, rawValue, rawMax, rawProgressText, rawDuration, Commons.I18n.formatNumber)
    // Update before opening so a fresh OSD starts at its new value; only
    // subsequent updates while it remains open animate the arc.
    iconKey = next.iconKey
    maxValue = next.maxValue
    hasProgress = next.hasProgress
    value = next.value
    message = next.message
    icon = next.icon
    duration = next.duration
    opened = true
    if (duration > 0) hideTimer.restart()
    else hideTimer.stop()
  }

  function open(payloadJson) {
    try {
      var p = JSON.parse(payloadJson || "{}")
      show(p.icon || "", p.message || "", p.value === undefined ? "" : String(p.value), p.max === undefined ? "100" : String(p.max), p.progressText || "", p.duration === undefined ? "1200" : String(p.duration))
    } catch (e) {}
  }

  function close() { opened = false }

  Timer {
    id: hideTimer
    interval: root.duration
    onTriggered: root.opened = false
  }

  ShellIpc {
    target: "osd"
    function show(payloadJson: string): string {
      root.open(payloadJson)
      return "ok"
    }
    function close(): string { root.close(); return "ok" }
    function state(): string { return root.opened ? "open" : "closed" }
    function ping(): string { return "ok" }
  }

  OverlayWindow {
    id: panel
    shown: root.opened || card.shown > 0
    shownKeyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "omarchy-osd"
    // Visual-only surface: keep the layer-shell input region empty so the OSD
    // never blocks clicks to the desktop below it.
    mask: Region {}

    Column {
      id: card
      property real shown: root.opened ? 1 : 0
      spacing: Style.space(6)
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Style.space(40)
      opacity: shown
      transform: Translate { y: (1 - card.shown) * Style.space(8) }

      Behavior on shown {
        NumberAnimation {
          duration: Style.duration(card.shown > 0 ? 180 : 120)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }

      // ---------- Disc with the progress arc ----------
      Item {
        id: disc
        visible: root.hasProgress
        width: root.discSize
        height: root.discSize
        anchors.horizontalCenter: parent.horizontalCenter

        Rectangle {
          anchors.fill: parent
          radius: width / 2
          gradient: Gradient {
            GradientStop { position: 0; color: root.glassTop }
            GradientStop { position: 1; color: root.glassBottom }
          }
          border.width: 1
          border.color: root.hairline

          Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            height: 1
            radius: 1
            color: root.highlight
          }
          Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            height: 1
            radius: 1
            color: Qt.rgba(0, 0, 0, 0.40)
          }
        }

        // Track ring
        Shape {
          anchors.fill: parent
          preferredRendererType: Shape.CurveRenderer
          ShapePath {
            strokeWidth: root.arcWidth
            strokeColor: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14)
            fillColor: "transparent"
            PathAngleArc {
              centerX: root.ringCenter
              centerY: root.ringCenter
              radiusX: root.arcRadius
              radiusY: root.arcRadius
              startAngle: -90
              sweepAngle: 359.99
            }
          }
        }

        // Soft glow under the progress arc while it has something to show
        Shape {
          anchors.fill: parent
          visible: root.fraction > 0.002 && !root.muted
          preferredRendererType: Shape.CurveRenderer
          ShapePath {
            strokeWidth: root.arcWidth + 6
            strokeColor: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
              centerX: root.ringCenter
              centerY: root.ringCenter
              radiusX: root.arcRadius
              radiusY: root.arcRadius
              startAngle: -90
              sweepAngle: 360 * root.fraction
            }
          }
        }

        // Progress arc
        Shape {
          anchors.fill: parent
          visible: root.fraction > 0.002
          preferredRendererType: Shape.CurveRenderer
          ShapePath {
            strokeWidth: root.arcWidth
            strokeColor: root.muted ? root.dim : root.accent
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
              centerX: root.ringCenter
              centerY: root.ringCenter
              radiusX: root.arcRadius
              radiusY: root.arcRadius
              startAngle: -90
              sweepAngle: 360 * root.fraction
            }
          }
        }

        // Center: icon + value
        Column {
          anchors.centerIn: parent
          spacing: Style.space(2)

          Text {
            textFormat: Text.PlainText
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.icon
            color: root.muted ? root.dim : root.accent
            font.family: Style.font.family
            font.pixelSize: Style.space(24)
          }
          Text {
            textFormat: Text.PlainText
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.valueText
            color: root.foreground
            font.family: "monospace"
            font.pixelSize: Style.space(16)
            font.weight: Font.DemiBold
          }
        }
      }

      // ---------- Media: a pill instead of the circle ----------
      Rectangle {
        id: mediaPill
        visible: !root.hasProgress
        anchors.horizontalCenter: parent.horizontalCenter
        width: mediaRow.implicitWidth + Style.space(36)
        height: Style.space(56)
        radius: height / 2
        gradient: Gradient {
          GradientStop { position: 0; color: root.glassTop }
          GradientStop { position: 1; color: root.glassBottom }
        }
        border.width: 1
        border.color: root.hairline

        Rectangle {
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.margins: 1
          height: 1
          radius: 1
          color: root.highlight
        }

        Row {
          id: mediaRow
          anchors.centerIn: parent
          spacing: Style.space(12)

          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            color: root.muted ? root.dim : root.accent
            font.family: Style.font.family
            font.pixelSize: Style.space(24)
          }
          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Style.space(280))
            text: root.message
            color: root.foreground
            font.family: Style.font.family
            font.pixelSize: Style.space(12)
            elide: Text.ElideRight
            maximumLineCount: 1
          }
        }
      }

      // ---------- Label under the disc ----------
      Text {
        textFormat: Text.PlainText
        visible: root.hasProgress && root.label !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.label
        color: root.dim
        font.family: "monospace"
        font.pixelSize: Style.space(9)
        font.letterSpacing: 1.2
        font.capitalization: Font.AllUppercase
      }
    }
  }
}
