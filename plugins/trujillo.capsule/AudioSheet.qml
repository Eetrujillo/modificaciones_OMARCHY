import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "file:///usr/share/omarchy/shell/plugins/panels/audio/Model.js" as AudioModel

// Audio content of the continuous glass sheet. Same functions and sources as
// the first-party audio panel — output and input sliders with mute, default
// output/source selection, the virtual-source fallback through wpctl and the
// per-app playback streams — with the volume part redesigned as the sheet's
// meter and header value. The first-party panel's Model.js (labels, glyphs,
// stream names) is reused as-is instead of being forked.
GlassSheet {
  id: root

  property bool opened: false
  shown: opened ? 1 : 0
  property QtObject bar: null

  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  readonly property var nodes: Pipewire.nodes ? Pipewire.nodes.values : []
  readonly property var mprisPlayers: Mpris.players ? Mpris.players.values : []

  readonly property var nodeNames: {
    var names = []
    for (var i = 0; i < nodes.length; i++)
      if (nodes[i] && nodes[i].name) names.push(String(nodes[i].name))
    return names
  }
  function platformHides(node) {
    return !!node && AudioNodes.platformHides(node.name, nodeNames)
  }

  readonly property var candidateSinks: {
    var list = []
    for (var i = 0; i < nodes.length; i++) {
      var n = nodes[i]
      if (!n || !n.isSink || n.isStream || platformHides(n)) continue
      list.push(n)
    }
    return list
  }
  readonly property var candidateSources: {
    var list = []
    for (var i = 0; i < nodes.length; i++) {
      var n = nodes[i]
      if (!n || n.isSink || n.isStream) continue
      if (!isAudioSource(n) && !AudioModel.isUntypedSource(n, sourceAvailability)) continue
      var name = n.name || ""
      if (name === "quickshell" || platformHides(n)) continue
      list.push(n)
    }
    return list
  }
  readonly property var candidateStreams: {
    var list = []
    for (var i = 0; i < nodes.length; i++) {
      var n = nodes[i]
      if (!n || !n.isStream || !isPlaybackStream(n)) continue
      if (String(n.name || "").indexOf("omarchy_speaker_tuning") === 0) continue
      if (platformHides(n)) continue
      list.push(n)
    }
    return list
  }

  property var sinkAvailability: ({})
  property bool sinkAvailabilityLoaded: false
  property var sourceAvailability: ({})
  property var cachedAudioSinks: []
  property var cachedAudioSources: []

  function isPlaybackStream(node) { return AudioModel.isPlaybackStream(node) }
  function isAudioSource(node) { return AudioModel.isAudioSource(node) }

  function sinkAvailable(node) {
    if (!node || !node.name || !sinkAvailabilityLoaded) return true
    return sinkAvailability[String(node.name)] !== false
  }

  readonly property var rawAudioSinks: {
    var list = []
    for (var i = 0; i < candidateSinks.length; i++)
      if (sinkAvailable(candidateSinks[i])) list.push(candidateSinks[i])
    if (sink && list.indexOf(sink) < 0) list.unshift(sink)
    return list
  }
  readonly property var rawAudioSources: {
    var list = candidateSources.slice()
    if (source && list.indexOf(source) < 0) list.unshift(source)
    return list
  }
  readonly property var audioSinks: rawAudioSinks.length > 0 ? rawAudioSinks : cachedAudioSinks
  readonly property var audioSources: rawAudioSources.length > 0 ? rawAudioSources : cachedAudioSources
  readonly property var audioStreams: {
    var list = []
    for (var i = 0; i < candidateStreams.length; i++)
      if (candidateStreams[i].audio) list.push(candidateStreams[i])
    return list
  }

  onRawAudioSinksChanged: if (rawAudioSinks.length > 0) cachedAudioSinks = rawAudioSinks
  onRawAudioSourcesChanged: if (rawAudioSources.length > 0) cachedAudioSources = rawAudioSources

  // Snapshot rows of primitives, never live PwNodes: a row holding the node
  // would dangle when PipeWire deletes it. Delegates resolve through nodeFor().
  property var displayAudioSinks: []
  property var displayAudioSources: []
  property var displayAudioStreams: []

  function rowSnapshot(list) { return AudioModel.rowSnapshot(list) }
  function nodeFor(row) {
    if (!row) return null
    for (var i = 0; i < nodes.length; i++) {
      var n = nodes[i]
      if (n && n.id === row.id && String(n.name || "") === row.name) return n
    }
    return null
  }
  function refreshDisplayAudioModels() {
    if (!opened) return
    displayAudioSinks = rowSnapshot(audioSinks)
    displayAudioSources = rowSnapshot(audioSources)
    displayAudioStreams = rowSnapshot(audioStreams)
  }
  function scheduleDisplayAudioModelRefresh() {
    if (!opened) return
    audioModelRefreshTimer.restart()
  }
  onAudioSinksChanged: scheduleDisplayAudioModelRefresh()
  onAudioSourcesChanged: scheduleDisplayAudioModelRefresh()
  onAudioStreamsChanged: scheduleDisplayAudioModelRefresh()

  // Volume sink: a DSP sink (speaker tuning, EasyEffects) is not where loudness
  // lives, so resolve the physical output the volume keys act on.
  property string volumeSinkName: ""
  property bool volumeSinkStale: false
  property int volumeSinkGeneration: 0
  property int volumeSinkRequest: -1

  readonly property var volumeSink: {
    if (volumeSinkName === "" || !sink) return sink
    if (volumeSinkName === String(sink.name)) return sink
    for (var i = 0; i < nodes.length; i++) {
      var n = nodes[i]
      if (n && n.isSink && !n.isStream && String(n.name) === volumeSinkName && n.audio) return n
    }
    return sink
  }
  onSinkChanged: Qt.callLater(resolveVolumeSink)
  onNodesChanged: volumeSinkResolveTimer.restart()

  function resolveVolumeSink() {
    volumeSinkGeneration++
    if (sink && String(sink.name).indexOf("alsa_output.") === 0) {
      volumeSinkName = String(sink.name)
      return
    }
    if (volumeSinkProc.running) {
      volumeSinkStale = true
      return
    }
    volumeSinkRequest = volumeSinkGeneration
    volumeSinkProc.running = true
  }

  readonly property real outputVolume: volumeSink && volumeSink.audio ? volumeSink.audio.volume : 0
  readonly property bool outputMuted: volumeSink && volumeSink.audio ? volumeSink.audio.muted : false
  readonly property bool inputViaWpctl: UntypedInput.active
  readonly property real inputVolume: inputViaWpctl ? UntypedInput.volume : (source && source.audio ? source.audio.volume : 0)
  readonly property bool inputMuted: inputViaWpctl ? UntypedInput.muted : (source && source.audio ? source.audio.muted : false)

  readonly property bool hasOutput: !!(volumeSink && volumeSink.audio)
  readonly property bool hasInput: !!(source && source.audio) || (inputViaWpctl && UntypedInput.known)
  readonly property bool anyAudible: (hasOutput && !outputMuted) || (hasInput && !inputMuted)

  function setOutputVolume(v) {
    if (!volumeSink || !volumeSink.audio) return outputVolume
    var volume = Math.max(0, Math.min(1, v))
    volumeSink.audio.volume = volume
    return volume
  }
  function setInputVolume(v) {
    if (inputViaWpctl) {
      UntypedInput.setVolume(v)
      return
    }
    if (!source || !source.audio) return
    source.audio.volume = Math.max(0, Math.min(1, v))
  }
  function toggleOutputMute() {
    if (volumeSink && volumeSink.audio) volumeSink.audio.muted = !volumeSink.audio.muted
  }
  function toggleInputMute() {
    if (inputViaWpctl) {
      if (UntypedInput.known) UntypedInput.setMuted(!UntypedInput.muted)
    } else if (source && source.audio) source.audio.muted = !source.audio.muted
  }
  function toggleAllMuted() {
    var mute = anyAudible
    if (hasOutput) volumeSink.audio.muted = mute
    if (hasInput && inputViaWpctl) UntypedInput.setMuted(mute)
    else if (hasInput) source.audio.muted = mute
  }
  function setDefaultSink(node) {
    if (!node) return
    Pipewire.preferredDefaultAudioSink = node
    if (node.id !== undefined && node.name) {
      Quickshell.execDetached(["omarchy-audio-output-set-default", String(node.id), String(node.name)])
    }
  }
  function setDefaultSource(node) {
    if (!node) return
    if (node.audio) Pipewire.preferredDefaultAudioSource = node
    if (node.id !== undefined && node.name) {
      Quickshell.execDetached(["omarchy-audio-input-set-default", String(node.id), String(node.name)])
    }
  }

  function nodeLabel(node) { return AudioModel.nodeLabel(node, Commons.I18n.t) }
  function sinkGlyph(node) { return AudioModel.sinkGlyph(node) }
  function sourceGlyph(node) { return AudioModel.sourceGlyph(node) }
  function streamLabel(node) { return AudioModel.streamLabel(node, mprisPlayers, audioStreams, Commons.I18n.t) }
  function outputVolumeName(volume, muted) { return AudioModel.outputVolumeName(volume, muted, Commons.I18n.t) }

  // ---- the sheet: volume presentation lives here ----
  title: "Audio"
  value: !hasOutput ? "sin salida"
    : (outputMuted ? "silenciado" : Math.round(outputVolume * 100) + " %")
  meter: hasOutput ? Math.max(0, Math.min(1, outputVolume)) : -1
  rows: []
  footLeft: hasOutput
    ? (outputMuted ? "salida silenciada" : "salida activa")
    : "sin salida"
  footRight: hasOutput ? nodeLabel(volumeSink) : ""

  headerContent: ToggleSwitch {
    visible: root.hasOutput || root.hasInput
    checked: root.anyAudible
    rounded: true
    foreground: root.foreground
    accent: root.accent
    onToggled: root.toggleAllMuted()
  }

  onOpenedChanged: {
    if (opened) {
      refreshDisplayAudioModels()
      resolveVolumeSink()
    } else {
      audioModelRefreshTimer.stop()
      displayAudioSinks = []
      displayAudioSources = []
      displayAudioStreams = []
    }
  }

  PwObjectTracker { objects: root.candidateSinks }
  PwObjectTracker { objects: root.candidateSources }
  PwObjectTracker { objects: root.candidateStreams }

  Process {
    id: sinkAvailabilityProc
    command: ["omarchy-audio-sink-availability"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.sinkAvailability = AudioModel.parseSinkAvailability(text)
        root.sinkAvailabilityLoaded = true
      }
    }
  }
  Process {
    id: sourceAvailabilityProc
    command: ["omarchy-audio-sink-availability", "sources"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.sourceAvailability = AudioModel.parseSinkAvailability(text)
    }
  }
  Process {
    id: volumeSinkProc
    command: ["omarchy-audio-output-sink"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (root.volumeSinkRequest === root.volumeSinkGeneration) root.volumeSinkName = String(text).trim()
      }
    }
    onExited: {
      if (!root.volumeSinkStale) return
      root.volumeSinkStale = false
      Qt.callLater(root.resolveVolumeSink)
    }
  }

  Timer {
    interval: 5000
    running: root.opened
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      if (!sinkAvailabilityProc.running) sinkAvailabilityProc.running = true
      if (!sourceAvailabilityProc.running) sourceAvailabilityProc.running = true
    }
  }
  Timer {
    id: volumeSinkResolveTimer
    interval: 120
    repeat: false
    onTriggered: root.resolveVolumeSink()
  }
  Timer {
    id: audioModelRefreshTimer
    interval: 75
    repeat: false
    onTriggered: root.refreshDisplayAudioModels()
  }

  // ---- body: sliders and clickable device/stream rows ----
  readonly property color activePill: Qt.rgba(accent.r, accent.g, accent.b, 0.13)
  readonly property color activeEdge: Qt.rgba(accent.r, accent.g, accent.b, 0.42)

  Column {
    width: parent.width
    spacing: 10

    // Volumen de salida — the redesigned volume part: header value + meter
    // above, percentage + slider here.
    Item {
      width: parent.width
      implicitHeight: Math.max(volLabel.implicitHeight, volValue.implicitHeight)

      Text {
        id: volLabel
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: "Volumen"
        color: root.foreground
        font.family: Style.font.family
        font.pixelSize: Style.space(12)
      }
      Text {
        id: volValue
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: !root.hasOutput ? ""
          : (root.outputMuted ? "silenciado" : Math.round(root.outputVolume * 100) + " %")
        color: root.dim
        font.family: "monospace"
        font.pixelSize: Style.space(11)
      }
    }

    PanelSlider {
      id: outputSlider
      bar: root.bar
      width: parent.width
      minimum: 0
      maximum: 1
      step: 0.05
      value: root.outputVolume
      opacity: root.outputMuted ? 0.5 : 1.0
      enabled: !!root.sink
      onMoved: function(v) { root.setOutputVolume(v) }
      onRightClicked: root.toggleOutputMute()
    }

    // Salidas
    Repeater {
      model: root.displayAudioSinks
      delegate: Rectangle {
        id: sinkRow
        required property var modelData
        readonly property var node: root.nodeFor(modelData)
        readonly property bool current: !!node && !!root.sink
          && node.id === root.sink.id && String(node.name || "") === String(root.sink.name || "")
        width: parent.width
        height: 28
        radius: height / 2
        color: current ? root.activePill : "transparent"
        border.width: current ? 1 : 0
        border.color: root.activeEdge

        Text {
          id: sinkIcon
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.leftMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          text: sinkRow.node ? root.sinkGlyph(sinkRow.node) : ""
          color: sinkRow.current ? root.accent : root.foreground
          font.family: Style.font.family
          font.pixelSize: Style.space(12)
        }
        Text {
          textFormat: Text.PlainText
          anchors.left: sinkIcon.right
          anchors.leftMargin: 8
          anchors.right: parent.right
          anchors.rightMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          text: sinkRow.node ? root.nodeLabel(sinkRow.node) : ""
          elide: Text.ElideRight
          color: sinkRow.current ? root.accent : root.foreground
          font.family: Style.font.family
          font.pixelSize: Style.space(12)
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: if (sinkRow.node) root.setDefaultSink(sinkRow.node)
        }
      }
    }

    // Micrófono
    Item {
      width: parent.width
      implicitHeight: Math.max(micLabel.implicitHeight, micValue.implicitHeight)

      Text {
        id: micLabel
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: "Micrófono"
        color: root.foreground
        font.family: Style.font.family
        font.pixelSize: Style.space(12)
      }
      Text {
        id: micValue
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: !root.hasInput ? "sin entrada"
          : (root.inputMuted ? "silenciado" : Math.round(root.inputVolume * 100) + " %")
        color: root.dim
        font.family: "monospace"
        font.pixelSize: Style.space(11)
      }
    }

    PanelSlider {
      id: inputSlider
      bar: root.bar
      width: parent.width
      visible: root.hasInput
      minimum: 0
      maximum: 1
      step: 0.05
      value: root.inputViaWpctl ? Math.max(0, Math.min(1, root.inputVolume)) : root.inputVolume
      opacity: root.inputMuted ? 0.5 : 1.0
      enabled: !!root.source || root.inputViaWpctl
      onMoved: function(v) { root.setInputVolume(v) }
      onRightClicked: root.toggleInputMute()
    }

    // Fuentes (micrófonos)
    Repeater {
      model: root.displayAudioSources
      delegate: Rectangle {
        id: sourceRow
        required property var modelData
        readonly property var node: root.nodeFor(modelData)
        readonly property bool current: !!node && !!root.source
          && node.id === root.source.id && String(node.name || "") === String(root.source.name || "")
        width: parent.width
        height: 28
        radius: height / 2
        color: current ? root.activePill : "transparent"
        border.width: current ? 1 : 0
        border.color: root.activeEdge

        Text {
          id: sourceIcon
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.leftMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          text: sourceRow.node ? root.sourceGlyph(sourceRow.node) : ""
          color: sourceRow.current ? root.accent : root.foreground
          font.family: Style.font.family
          font.pixelSize: Style.space(12)
        }
        Text {
          textFormat: Text.PlainText
          anchors.left: sourceIcon.right
          anchors.leftMargin: 8
          anchors.right: parent.right
          anchors.rightMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          text: sourceRow.node ? root.nodeLabel(sourceRow.node) : ""
          elide: Text.ElideRight
          color: sourceRow.current ? root.accent : root.foreground
          font.family: Style.font.family
          font.pixelSize: Style.space(12)
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: if (sourceRow.node) root.setDefaultSource(sourceRow.node)
        }
      }
    }

    // Aplicaciones (streams de reproducción)
    Repeater {
      model: root.displayAudioStreams
      delegate: Column {
        id: streamRow
        required property var modelData
        readonly property var node: root.nodeFor(modelData)
        readonly property real streamVolume: node && node.audio ? node.audio.volume : 0
        readonly property bool streamMuted: node && node.audio ? node.audio.muted : false
        width: parent.width
        spacing: 2

        Item {
          width: parent.width
          implicitHeight: Math.max(streamIcon.implicitHeight, streamName.implicitHeight, streamPct.implicitHeight)

          Text {
            id: streamIcon
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: streamRow.streamMuted ? "󰝟" : "󰕾"
            color: root.foreground
            font.family: Style.font.family
            font.pixelSize: Style.space(12)
            opacity: streamRow.streamMuted ? 0.5 : 1.0
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: if (streamRow.node && streamRow.node.audio) streamRow.node.audio.muted = !streamRow.node.audio.muted
            }
          }
          Text {
            id: streamName
            textFormat: Text.PlainText
            anchors.left: streamIcon.right
            anchors.leftMargin: 8
            anchors.right: streamPct.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: streamRow.node ? root.streamLabel(streamRow.node) : ""
            elide: Text.ElideRight
            color: root.foreground
            font.family: Style.font.family
            font.pixelSize: Style.space(12)
          }
          Text {
            id: streamPct
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(streamRow.streamVolume * 100) + "%"
            color: root.dim
            font.family: "monospace"
            font.pixelSize: Style.space(11)
            opacity: streamRow.streamMuted ? 0.5 : 1.0
          }
        }

        PanelSlider {
          bar: root.bar
          width: parent.width
          minimum: 0
          maximum: 1.5
          step: 0.05
          value: streamRow.streamVolume
          opacity: streamRow.streamMuted ? 0.5 : 1.0
          onMoved: function(v) {
            if (streamRow.node && streamRow.node.audio) streamRow.node.audio.volume = v
          }
          onRightClicked: {
            if (streamRow.node && streamRow.node.audio) streamRow.node.audio.muted = !streamRow.node.audio.muted
          }
        }
      }
    }
  }
}
