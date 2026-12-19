import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
Item {
id: root
property var shell: null
readonly property string pluginId: "io.github.ningymd.hyprscroll-easyconfig"
readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/hyprscroll-easyconfig"
readonly property string livePath: stateDir + "/live.json"
readonly property string defaultPath: stateDir + "/default.json"
readonly property string quattroPath: Quickshell.env("HOME") + "/.config/hypr/autoscroll-sensitivity"
property real sensitivity: 4.0
property real acceleration: 1.075
property int maxSpeed: 1500
property real defaultSensitivity: 4.0
property real defaultAcceleration: 1.075
property int defaultMaxSpeed: 1500
function clampRound(val, min, max, decimals) {
const clamped = Math.max(min, Math.min(max, Number(val)))
const factor = Math.pow(10, decimals)
return Math.round(clamped * factor) / factor
}
function shellQuote(s) {
return "'" + String(s).replace(/'/g, "'\\''") + "'"
}
function runDetached(argv) {
Quickshell.execDetached(argv)
}
function applyLive(sens, accel, maxSpd) {
sensitivity = clampRound(sens, 0.1, 20.0, 2)
acceleration = clampRound(accel, 1.0, 5.0, 3)
maxSpeed = Math.round(clampRound(maxSpd, 100, 10000, 0))
const payload = JSON.stringify({
sensitivity: sensitivity,
acceleration: acceleration,
max_speed: maxSpeed
})
const cmd = "mkdir -p " + shellQuote(stateDir) + " && "
+ "printf '%s\n' " + shellQuote(payload) + " > " + shellQuote(livePath) + " && "
+ "hyprctl hypr-autoscroll sensitivity " + sensitivity + " >/dev/null 2>&1; "
+ "hyprctl keyword plugin:hypr_autoscroll:sensitivity " + sensitivity + " >/dev/null 2>&1; "
+ "hyprctl keyword plugin:hypr_autoscroll:acceleration " + acceleration + " >/dev/null 2>&1; "
+ "hyprctl keyword plugin:hypr_autoscroll:max_speed " + maxSpeed + " >/dev/null 2>&1"
runDetached(["bash", "-c", cmd])
}
function saveAsDefault() {
    liveFile.reload()
    const cmd = "mkdir -p " + shellQuote(stateDir)
      + " && if [ -f " + shellQuote(livePath) + " ]; then cp " + shellQuote(livePath) + " " + shellQuote(defaultPath) + "; fi"
      + " && notify-send 'HyprScroll' 'Saved current settings as default'"
    runDetached(["bash", "-c", cmd])
    defaultFile.reload()
  }

  function resetToDefault() {
    const cmd = "mkdir -p " + shellQuote(stateDir)
      + " && if [ -f " + shellQuote(defaultPath) + " ]; then cp " + shellQuote(defaultPath) + " " + shellQuote(livePath) + "; else rm -f " + shellQuote(livePath) + "; fi"
      + " && notify-send 'HyprScroll' 'Restored saved default'"
    runDetached(["bash", "-c", cmd])
    defaultFile.reload()
    liveFile.reload()
  }

  function toggleAutoScroll() {
runDetached(["bash", "-c", "hyprctl hypr-autoscroll toggle >/dev/null 2>&1"])
}
function syncMenuEntries(install) {
    const py = [
      "import json, os, re, sys",
      "p = os.path.expanduser('~/.config/omarchy/extensions/omarchy-menu.jsonc')",
      "os.makedirs(os.path.dirname(p), exist_ok=True)",
      "raw = open(p).read() if os.path.exists(p) and os.path.getsize(p) > 0 else '{}'",
      "raw = re.sub(r'//.*', '', raw)",
      "raw = re.sub(r',\\s*([}\\]])', r'\\1', raw)",
      "try: d = json.loads(raw)",
      "except Exception: d = {}",
      "d = {k: v for k, v in d.items() if not k.startswith('trigger.hyprscroll')}",
      "if sys.argv[1] == '1':",
      "    d['trigger.hyprscroll'] = {'icon': '\udb80\udf7d', 'label': 'HyprScroll', 'action': 'omarchy-shell shell summon io.github.ningymd.hyprscroll-easyconfig'}",
      "with open(p, 'w') as f: json.dump(d, f, indent=2)"
    ].join("\n")
    runDetached(["python3", "-c", py, install ? "1" : "0"])
  }

  FileView {
id: defaultFile
path: root.defaultPath
printErrors: false
onLoaded: {
try {
const d = JSON.parse(defaultFile.text())
if (d.sensitivity !== undefined) root.defaultSensitivity = Number(d.sensitivity)
if (d.acceleration !== undefined) root.defaultAcceleration = Number(d.acceleration)
if (d.max_speed !== undefined) root.defaultMaxSpeed = Number(d.max_speed)
} catch (e) {}
}
}
FileView {
id: liveFile
path: root.livePath
printErrors: false
onLoaded: {
try {
const d = JSON.parse(liveFile.text())
const s = d.sensitivity !== undefined ? Number(d.sensitivity) : root.defaultSensitivity
const a = d.acceleration !== undefined ? Number(d.acceleration) : root.defaultAcceleration
const m = d.max_speed !== undefined ? Number(d.max_speed) : root.defaultMaxSpeed
root.applyLive(s, a, m)
} catch (e) {
root.applyLive(root.defaultSensitivity, root.defaultAcceleration, root.defaultMaxSpeed)
}
}
onLoadFailed: {
root.applyLive(root.defaultSensitivity, root.defaultAcceleration, root.defaultMaxSpeed)
}
}
Component.onCompleted: {
syncMenuEntries(true)
}
Component.onDestruction: {
syncMenuEntries(false)
runDetached(["bash", "-c", "hyprctl hypr-autoscroll sensitivity 4.0 >/dev/null 2>&1; hyprctl keyword plugin:hypr_autoscroll:sensitivity 4.0 >/dev/null 2>&1; hyprctl keyword plugin:hypr_autoscroll:acceleration 1.075 >/dev/null 2>&1; hyprctl keyword plugin:hypr_autoscroll:max_speed 1500 >/dev/null 2>&1"])
}
ShellIpc {
target: root.pluginId
function toggle(): string {
root.toggleAutoScroll()
return "toggled"
}
function reset(): string {
root.resetToDefault()
return "reset"
}
function save(): string {
root.saveAsDefault()
return "saved"
}
function status(): string {
return JSON.stringify({
sensitivity: root.sensitivity,
acceleration: root.acceleration,
max_speed: root.maxSpeed
})
}
}
}