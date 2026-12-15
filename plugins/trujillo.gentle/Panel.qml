import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Bar icon that opens Gentle Shell in a terminal of its own.
//
// It launches through omarchy-launch-tui with the same app-id Omarchy uses for
// agent windows, so a Gentle Shell window lands under the org.omarchy.agent
// window class and shares its rules and styling with the crash toast's
// hand-off and the agents panel picker.
BarWidget {
  id: root
  moduleName: "trujillo.gentle"

  function launch() {
    if (!root.bar) return
    root.bar.run("omarchy-launch-tui --app-id=org.omarchy.agent /home/trujillo/.local/bin/gentle-shell")
  }

  implicitWidth: button.implicitWidth
  implicitHeight: 24

  // Capsule-dark skin: the same glass pill the capsule draws around its icons.
  Rectangle {
    anchors.centerIn: button
    width: button.width + 4
    height: 24
    radius: height / 2
    z: -1
    gradient: Gradient {
      GradientStop { position: 0; color: Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.62) }
      GradientStop { position: 1; color: Qt.rgba(Qt.darker(Commons.Color.background, 1.35).r, Qt.darker(Commons.Color.background, 1.35).g, Qt.darker(Commons.Color.background, 1.35).b, 0.78) }
    }
    border.width: 1
    border.color: Qt.rgba(root.bar ? root.bar.barForeground.r : Commons.Color.foreground.r, root.bar ? root.bar.barForeground.g : Commons.Color.foreground.g, root.bar ? root.bar.barForeground.b : Commons.Color.foreground.b, 0.16)
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // Pi's own letter, so the glyph needs no icon font and never renders as a
    // missing box when a theme changes the bar family.
    text: "\u03c0"
    slotSize: Style.bar.statusSlot
    tooltipText: "Gentle Shell"
    onPressed: root.launch()
  }
}
