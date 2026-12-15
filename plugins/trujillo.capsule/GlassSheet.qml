import QtQuick
import qs.Commons
import qs.Commons as Commons

// Shared piece of the "capsule dark" direction: the continuous glass sheet.
// One material for the capsule and the panel it opens — translucent gradient,
// 1 px hairline, radius 22, no accent border and no arrow. The header holds
// the title and value plus an optional control on the trailing edge (the
// Bluetooth switch), then a thin meter, pill rows and a footer line.
Item {
  id: root

  // Theme-mapped tokens; the glass alphas are the direction's own values.
  property color sheetBase: Commons.Color.background
  property color foreground: Commons.Color.foreground
  property color accent: Commons.Color.accent
  property color urgent: Commons.Color.urgent

  readonly property color dim: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.55)
  readonly property color hairline: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.16)
  // QML has no backdrop blur behind a layer-shell popup, so the glass carries a
  // higher tint than the artboard: the same gradient reads over any wallpaper
  // and nothing behind bleeds through the rows.
  readonly property color glassTop: Qt.rgba(sheetBase.r, sheetBase.g, sheetBase.b, 0.90)
  readonly property color glassBottom: Qt.rgba(sheetBase.r, sheetBase.g, sheetBase.b, 0.96)
  readonly property color highlight: Qt.rgba(1, 1, 1, 0.055)

  property real radius: 22
  property string title: ""
  property string value: ""
  property real meter: -1 // 0..1; negative hides the meter
  property string footLeft: ""
  property string footRight: ""
  property var rows: [] // [{ label, value, active }]
  property int rowHeight: 28

  // 0 closed -> 1 open. Drives the sheet's entrance: opacity and a -6 px lift.
  property real shown: 0

  // Critical state (artboard's simulator): the hairline and the meter turn
  // amber; sheets with their own energy drawing read it too.
  property bool critical: false

  // A sheet asks its host to close (for example before summoning the speed
  // test panel, which takes over the screen).
  signal closeRequested()

  // Trailing-edge control of the header row (for example a ToggleSwitch).
  property alias headerContent: headerSlot.data
  // Extra objects (controls or non-visual Process/Timer owners); nothing in
  // the current direction puts visible content here.
  default property alias extraContent: extraCol.data

  implicitWidth: 300
  implicitHeight: column.implicitHeight + 14 + 12

  opacity: shown
  scale: 0.97 + 0.03 * shown
  transformOrigin: Item.Top

  Behavior on shown {
    NumberAnimation {
      duration: Style.duration(shown > 0 ? 180 : 120)
      easing.type: Easing.Bezier
      easing.bezierCurve: Style.easeOut
    }
  }

  Rectangle {
    id: sheet
    anchors.fill: parent
    radius: root.radius
    gradient: Gradient {
      GradientStop { position: 0; color: root.glassTop }
      GradientStop { position: 1; color: root.glassBottom }
    }
    border.width: 1
    border.color: root.critical
      ? Qt.rgba(root.urgent.r, root.urgent.g, root.urgent.b, 0.34)
      : root.hairline

    // Inset top highlight and bottom shade: the capsule's inner light.
    Rectangle {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: 1
      height: 1
      radius: 1
      color: root.highlight
    }
    Rectangle {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.margins: 1
      height: 1
      radius: 1
      color: Qt.rgba(0, 0, 0, 0.40)
    }
  }

  Column {
    id: column
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.margins: 14
    spacing: 10

    Item {
      width: parent.width
      implicitHeight: Math.max(titleCol.implicitHeight, headerSlot.implicitHeight)

      Column {
        id: titleCol
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Text {
          textFormat: Text.PlainText
          text: root.title
          color: root.foreground
          font.family: Style.font.family
          font.pixelSize: Style.space(12)
          font.weight: Font.DemiBold
        }
        Text {
          textFormat: Text.PlainText
          visible: root.value.length > 0
          text: root.value
          color: root.dim
          font.family: Style.font.family
          font.pixelSize: Style.space(10)
        }
      }

      Row {
        id: headerSlot
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
      }
    }

    Item {
      width: parent.width
      visible: root.meter >= 0
      implicitHeight: 4

      Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.12)
      }
      Rectangle {
        height: parent.height
        radius: height / 2
        color: root.critical ? root.urgent : root.accent
        width: Math.max(0, Math.min(1, root.meter)) * (parent.width - 2)
        Behavior on width {
          NumberAnimation { duration: Style.duration(320); easing.type: Easing.OutCubic }
        }
      }
    }

    Column {
      width: parent.width
      visible: root.rows.length > 0
      spacing: 0

      Repeater {
        model: root.rows
        delegate: Rectangle {
          required property var modelData
          width: parent.width
          height: root.rowHeight
          radius: height / 2
          readonly property bool active: !!modelData.active
          color: active ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.13) : "transparent"
          border.width: active ? 1 : 0
          border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.42)

          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.right: valueText.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: modelData.label || ""
            elide: Text.ElideRight
            color: parent.active ? root.accent : root.foreground
            font.family: Style.font.family
            font.pixelSize: Style.space(12)
          }
          Text {
            id: valueText
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: modelData.value || ""
            color: parent.active ? root.foreground : root.dim
            font.family: "monospace"
            font.pixelSize: Style.space(11)
          }
        }
      }
    }

    Column {
      id: extraCol
      width: parent.width
      visible: children.length > 0
    }

    Column {
      width: parent.width
      visible: root.footLeft.length > 0 || root.footRight.length > 0
      spacing: 8

      Rectangle {
        width: parent.width
        height: 1
        color: root.hairline
      }
      Item {
        width: parent.width
        implicitHeight: Math.max(footL.implicitHeight, footR.implicitHeight)
        Text {
          id: footL
          textFormat: Text.PlainText
          anchors.left: parent.left
          text: root.footLeft
          color: root.dim
          font.family: "monospace"
          font.pixelSize: Style.space(10)
        }
        Text {
          id: footR
          textFormat: Text.PlainText
          anchors.right: parent.right
          text: root.footRight
          color: root.dim
          font.family: "monospace"
          font.pixelSize: Style.space(10)
        }
      }
    }
  }
}
