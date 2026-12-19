pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
Item {
  id: root
  property var shell: null
  property var manifest: null
  property bool opened: false
  readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/hyprscroll-easyconfig"
  readonly property string livePath: stateDir + "/live.json"
  readonly property string defaultPath: stateDir + "/default.json"
  readonly property string quattroPath: Quickshell.env("HOME") + "/.config/hypr/autoscroll-sensitivity"
  property real sensVal: 4.0
  property real accelVal: 1.075
  property int maxVal: 1500
  function open(payloadJson) {
    panelLiveReader.reload()
    liveHyprQuery.running = true
    root.opened = true
    Qt.callLater(function() {
      if (root.opened) card.forceActiveFocus()
    })
  }

  function close() {
    root.opened = false
  }

  function dismiss() {
    if (root.shell && typeof root.shell.hide === "function") {
      root.shell.hide((root.manifest && root.manifest.id) || "io.github.ningymd.hyprscroll-easyconfig")
    } else {
      close()
    }
  }

  function clampRound(val, min, max, decimals) {
    const clamped = Math.max(min, Math.min(max, Number(val)))
    const factor = Math.pow(10, decimals)
    return Math.round(clamped * factor) / factor
  }

  function pushLive(saveDefault) {
    sensVal = clampRound(sensVal, 0.1, 20.0, 2)
    accelVal = clampRound(accelVal, 1.0, 5.0, 3)
    maxVal = Math.round(clampRound(maxVal, 100, 10000, 0))

    const payload = JSON.stringify({
      sensitivity: sensVal,
      acceleration: accelVal,
      max_speed: maxVal
    })

    const q = "'" + payload.replace(/'/g, "'\\''") + "'"
    let cmd = "mkdir -p '" + stateDir + "' && printf '%s\\n' " + q + " > '" + livePath + "' && "
      + "hyprctl hypr-autoscroll sensitivity " + sensVal + " >/dev/null 2>&1; "
      + "hyprctl keyword plugin:hypr_autoscroll:sensitivity " + sensVal + " >/dev/null 2>&1; "
      + "hyprctl keyword plugin:hypr_autoscroll:acceleration " + accelVal + " >/dev/null 2>&1; "
      + "hyprctl keyword plugin:hypr_autoscroll:max_speed " + maxVal + " >/dev/null 2>&1"

    if (saveDefault) {
      cmd += " && cp '" + livePath + "' '" + defaultPath + "' && notify-send 'HyprScroll' 'Saved defaults (Sens: " + sensVal + ")'"
    }

    Quickshell.execDetached(["bash", "-c", cmd])
  }

  Process {
    id: liveHyprQuery
    command: ["hyprctl", "-j", "hypr-autoscroll"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const d = JSON.parse(text)
          if (d.sensitivity !== undefined) {
            root.sensVal = root.clampRound(Number(d.sensitivity), 0.1, 20.0, 2)
          }
        } catch (e) {}
      }
    }
  }

  function resetToSavedDefault() {
    const cmd = "mkdir -p '" + stateDir + "' && if [ -f '" + defaultPath + "' ]; then cp '" + defaultPath + "' '" + livePath + "'; else rm -f '" + livePath + "'; fi"
    Quickshell.execDetached(["bash", "-c", cmd])
    defaultReader.reload()
    Qt.callLater(function() {
      root.pushLive(false)
      Quickshell.execDetached(["notify-send", "HyprScroll", "Restored saved default (Sens: " + root.sensVal + ")"])
    })
  }

  function toggleAutoScroll() {
      Quickshell.execDetached(["bash", "-c", "hyprctl hypr-autoscroll toggle >/dev/null 2>&1"])
    }
    FileView {
      id: defaultReader
      path: root.defaultPath
      printErrors: false
      onLoaded: {
        try {
          const d = JSON.parse(defaultReader.text())
          root.sensVal = d.sensitivity !== undefined ? Number(d.sensitivity) : 4.0
          root.accelVal = d.acceleration !== undefined ? Number(d.acceleration) : 1.075
          root.maxVal = d.max_speed !== undefined ? Number(d.max_speed) : 1500
        } catch (e) {}
      }
      onLoadFailed: {
        root.sensVal = 4.0
        root.accelVal = 1.075
        root.maxVal = 1500
      }
    }
    FileView {
      id: panelLiveReader
      path: root.livePath
      printErrors: false
      onLoaded: {
        try {
          const d = JSON.parse(panelLiveReader.text())
          if (d.sensitivity !== undefined) root.sensVal = Number(d.sensitivity)
          if (d.acceleration !== undefined) root.accelVal = Number(d.acceleration)
          if (d.max_speed !== undefined) root.maxVal = Number(d.max_speed)
        } catch (e) {}
      }
    }
    PanelWindow {
      id: win
      visible: root.opened
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
        MouseArea {
          anchors.fill: parent
          onClicked: root.dismiss()
        }
      }
      Rectangle {
        id: card
        anchors.centerIn: parent
        width: Style.space(340)
        height: col.implicitHeight + Style.space(32)
        radius: Style.space(12)
        color: Commons.Color.background
        border.width: 1
        border.color: Qt.alpha(Commons.Color.foreground, 0.2)
        MouseArea {
          anchors.fill: parent
        }
        Keys.onEscapePressed: root.dismiss()
        focus: root.opened
        ColumnLayout {
          id: col
          anchors.fill: parent
          anchors.margins: Style.space(16)
          spacing: Style.spacing.md
          Text {
            text: "HyprScroll EasyConfig"
            color: Commons.Color.foreground
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.weight: Font.DemiBold
          }
          // Top full-width Toggle Auto-Scroll button
          Button {
            text: "Toggle Auto-Scroll"
            Layout.fillWidth: true
            onClicked: root.toggleAutoScroll()
          }
          Text {
            text: "Hover over any box and scroll wheel to tune"
            color: Qt.darker(Commons.Color.foreground, 1.5)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
          // Sensitivity Row (±0.1)
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.spacing.sm
            Text {
              text: "Sensitivity"
              color: Commons.Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              Layout.fillWidth: true
            }
            Rectangle {
              Layout.preferredWidth: Style.space(110)
              Layout.preferredHeight: Style.space(34)
              radius: Style.space(6)
              color: Qt.lighter(Commons.Color.background, 1.15)
              border.width: 1
              border.color: Qt.lighter(Commons.Color.background, 1.15)
              HoverHandler {
                id: sensHover
              }
              WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                  const dir = event.angleDelta.y > 0 ? 1 : -1
                  root.sensVal = root.clampRound(root.sensVal + dir * 0.1, 0.1, 20.0, 2)
                  root.pushLive(false)
                }
              }
              TextInput {
                anchors.fill: parent
                anchors.margins: Style.space(6)
                verticalAlignment: TextInput.AlignVCenter
                horizontalAlignment: TextInput.AlignRight
                color: Commons.Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                text: root.sensVal.toFixed(2)
                validator: DoubleValidator {
                  bottom: 0.1; top: 20.0; decimals: 2
                }
                onEditingFinished: {
                  const parsed = parseFloat(text)
                  if (!isNaN(parsed)) {
                    root.sensVal = root.clampRound(parsed, 0.1, 20.0, 2)
                    root.pushLive(false)
                  }
                }
              }
            }
          }
          // Acceleration Row (±0.005)
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.spacing.sm
            Text {
              text: "Acceleration"
              color: Commons.Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              Layout.fillWidth: true
            }
            Rectangle {
              Layout.preferredWidth: Style.space(110)
              Layout.preferredHeight: Style.space(34)
              radius: Style.space(6)
              color: Qt.lighter(Commons.Color.background, 1.15)
              border.width: 1
              border.color: Qt.lighter(Commons.Color.background, 1.15)
              HoverHandler {
                id: accelHover
              }
              WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                  const dir = event.angleDelta.y > 0 ? 1 : -1
                  root.accelVal = root.clampRound(root.accelVal + dir * 0.005, 1.0, 5.0, 3)
                  root.pushLive(false)
                }
              }
              TextInput {
                anchors.fill: parent
                anchors.margins: Style.space(6)
                verticalAlignment: TextInput.AlignVCenter
                horizontalAlignment: TextInput.AlignRight
                color: Commons.Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                text: root.accelVal.toFixed(3)
                validator: DoubleValidator {
                  bottom: 1.0; top: 5.0; decimals: 3
                }
                onEditingFinished: {
                  const parsed = parseFloat(text)
                  if (!isNaN(parsed)) {
                    root.accelVal = root.clampRound(parsed, 1.0, 5.0, 3)
                    root.pushLive(false)
                  }
                }
              }
            }
          }
          // Max Speed Row (±100)
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.spacing.sm
            Text {
              text: "Max Speed"
              color: Commons.Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              Layout.fillWidth: true
            }
            Rectangle {
              Layout.preferredWidth: Style.space(110)
              Layout.preferredHeight: Style.space(34)
              radius: Style.space(6)
              color: Qt.lighter(Commons.Color.background, 1.15)
              border.width: 1
              border.color: Qt.lighter(Commons.Color.background, 1.15)
              HoverHandler {
                id: maxHover
              }
              WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                  const dir = event.angleDelta.y > 0 ? 1 : -1
                  root.maxVal = Math.round(root.clampRound(root.maxVal + dir * 100, 100, 10000, 0))
                  root.pushLive(false)
                }
              }
              TextInput {
                anchors.fill: parent
                anchors.margins: Style.space(6)
                verticalAlignment: TextInput.AlignVCenter
                horizontalAlignment: TextInput.AlignRight
                color: Commons.Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                text: String(root.maxVal)
                validator: IntValidator {
                  bottom: 100; top: 10000
                }
                onEditingFinished: {
                  const parsed = parseInt(text, 10)
                  if (!isNaN(parsed)) {
                    root.maxVal = Math.round(root.clampRound(parsed, 100, 10000, 0))
                    root.pushLive(false)
                  }
                }
              }
            }
          }
          // Dedicated full-width line for Save & Close
          Button {
            text: "Save && Close"
            Layout.fillWidth: true
            onClicked: {
              root.pushLive(false)
              root.dismiss()
            }
          }
          // Shared bottom row for default buttons
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.spacing.sm
            Button {
              text: "Reset to Default"
              Layout.fillWidth: true
              onClicked: root.resetToSavedDefault()
            }
            Button {
              text: "Save as Default"
              Layout.fillWidth: true
              onClicked: root.pushLive(true)
            }
          }
        }
      }
    }
  }