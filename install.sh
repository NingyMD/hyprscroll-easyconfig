#!/usr/bin/env bash
set -euo pipefail

BIN_DIR="$HOME/.local/bin"
HYPR_DIR="$HOME/.config/hypr"
OMARCHY_EXT_DIR="$HOME/.config/omarchy/extensions"

mkdir -p "$BIN_DIR" "$HYPR_DIR" "$OMARCHY_EXT_DIR"

# 1. Pre-create both Lua state files immediately so Hyprland never hits a missing file
DEFAULT_LUA="$HYPR_DIR/hyprscroll-defaults.lua"
LIVE_LUA="$HYPR_DIR/hyprscroll-live.lua"

if [ ! -s "$DEFAULT_LUA" ]; then
    cat > "$DEFAULT_LUA" <<'EOF'
hl.config({
  plugin = {
    hypr_autoscroll = {
      sensitivity = 4.0,
      acceleration = 1.075,
      max_speed = 1500.0,
    },
  },
})
EOF
fi

if [ ! -s "$LIVE_LUA" ]; then
    cp "$DEFAULT_LUA" "$LIVE_LUA"
fi

# 2. Install the controller script
cat > "$BIN_DIR/hyprscroll-ctl" <<'EOF'
#!/usr/bin/env bash

HYPR_DIR="$HOME/.config/hypr"
LUA_DEFAULT="$HYPR_DIR/hyprscroll-defaults.lua"
LUA_LIVE="$HYPR_DIR/hyprscroll-live.lua"
QUATTRO_SENS="$HYPR_DIR/autoscroll-sensitivity"

write_lua() {
    local target="$1" sens="$2" accel="$3" max="$4"
    cat > "$target" <<LUA
hl.config({
  plugin = {
    hypr_autoscroll = {
      sensitivity = $sens,
      acceleration = $accel,
      max_speed = $max,
    },
  },
})
LUA
}

# Ensure state files always exist
[ -s "$LUA_DEFAULT" ] || write_lua "$LUA_DEFAULT" "4.0" "1.075" "1500.0"
[ -s "$LUA_LIVE" ] || cp "$LUA_DEFAULT" "$LUA_LIVE"

get_val() {
    grep -E "^\s*$2\s*=" "$1" | sed -E 's/[^0-9.]//g'
}

apply_live_state() {
    local sens accel max
    sens=$(get_val "$LUA_LIVE" sensitivity)
    accel=$(get_val "$LUA_LIVE" acceleration)
    max=$(get_val "$LUA_LIVE" max_speed)

    hyprctl hypr-autoscroll sensitivity "${sens:-4.0}" >/dev/null 2>&1 || true
    hyprctl keyword plugin:hypr_autoscroll:acceleration "${accel:-1.075}" >/dev/null 2>&1 || true
    hyprctl keyword plugin:hypr_autoscroll:max_speed "${max:-1500.0}" >/dev/null 2>&1 || true
    hyprctl reload >/dev/null 2>&1 || true
    hyprctl hypr-autoscroll sensitivity "${sens:-4.0}" >/dev/null 2>&1 || true
}

case "${1:-}" in
    apply-live)
        apply_live_state
        ;;
    toggle)
        hyprctl hypr-autoscroll toggle >/dev/null 2>&1
        notify-send "HyprScroll" "Toggled auto-scroll mode"
        ;;
    reset)
        cp "$LUA_DEFAULT" "$LUA_LIVE"
        apply_live_state
        SENS=$(get_val "$LUA_LIVE" sensitivity)
        notify-send "HyprScroll" "Restored saved default (Sens=$SENS)"
        ;;
    factory-reset)
        write_lua "$LUA_LIVE" "4.0" "1.075" "1500.0"
        apply_live_state
        notify-send "HyprScroll" "Reset to factory defaults (4.0 / 1.075 / 1500)"
        ;;
    save)
        cp "$LUA_LIVE" "$LUA_DEFAULT"
        SENS=$(get_val "$LUA_DEFAULT" sensitivity)
        [ -d "$HYPR_DIR" ] && echo "$SENS" > "$QUATTRO_SENS"
        notify-send "HyprScroll" "Saved current settings as default (Sens=$SENS)"
        ;;
    gui)
        python3 - <<'PY'
import os, re, json, subprocess, gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk

LIVE_FILE = os.path.expanduser("~/.config/hypr/hyprscroll-live.lua")

def read_vals():
    vals = {"sensitivity": 4.0, "acceleration": 1.075, "max_speed": 1500.0}
    if os.path.exists(LIVE_FILE):
        text = open(LIVE_FILE).read()
        for k in vals:
            m = re.search(rf"{k}\s*=\s*([0-9.]+)", text)
            if m:
                vals[k] = float(m.group(1))
    try:
        out = subprocess.check_output(["hyprctl", "-j", "hypr-autoscroll"], stderr=subprocess.DEVNULL)
        data = json.loads(out)
        if "sensitivity" in data:
            vals["sensitivity"] = float(data["sensitivity"])
    except Exception:
        pass
    return vals

def save_and_reload(vals):
    with open(LIVE_FILE, "w") as f:
        f.write(f"""hl.config({{
  plugin = {{
    hypr_autoscroll = {{
      sensitivity = {vals['sensitivity']},
      acceleration = {vals['acceleration']},
      max_speed = {vals['max_speed']},
    }},
  }},
}})
""")
    subprocess.run(["hyprctl", "reload"], stdout=subprocess.DEVNULL)
    subprocess.run(["hyprctl", "hypr-autoscroll", "sensitivity", str(vals["sensitivity"])], stdout=subprocess.DEVNULL)

vals = read_vals()

win = Gtk.Window(title="HyprScroll Settings")
win.set_default_size(320, 210)
win.set_border_width(14)

grid = Gtk.Grid(column_spacing=12, row_spacing=10)
win.add(grid)

specs = [
    ("Sensitivity", "sensitivity", 0.1, 0.1, 20.0, 2),
    ("Acceleration", "acceleration", 0.005, 1.0, 5.0, 3),
    ("Max Speed", "max_speed", 100.0, 100.0, 10000.0, 0),
]

spins = []

for row, (label_text, key, step, low, high, digits) in enumerate(specs):
    lbl = Gtk.Label(label=label_text, xalign=0)
    adj = Gtk.Adjustment(value=vals[key], lower=low, upper=high, step_increment=step, page_increment=step*5)
    spin = Gtk.SpinButton(adjustment=adj, climb_rate=step, digits=digits)
    spin.set_numeric(True)
    spin.set_update_policy(Gtk.SpinButtonUpdatePolicy.ALWAYS)
    spin.set_hexpand(True)
    spin.add_events(Gdk.EventMask.SCROLL_MASK)
    spins.append((spin, key, digits))

    def on_scroll(widget, event, s=step, k=key, d=digits):
        if event.direction == Gdk.ScrollDirection.UP:
            widget.set_value(widget.get_value() + s)
        elif event.direction == Gdk.ScrollDirection.DOWN:
            widget.set_value(widget.get_value() - s)
        if k == "sensitivity":
            subprocess.run(["hyprctl", "hypr-autoscroll", "sensitivity", str(round(widget.get_value(), d))], stdout=subprocess.DEVNULL)
        return True

    spin.connect("scroll-event", on_scroll)
    grid.attach(lbl, 0, row, 1, 1)
    grid.attach(spin, 1, row, 1, 1)

def commit_all():
    for spin, key, digits in spins:
        spin.update()
        vals[key] = round(spin.get_value(), digits)
    save_and_reload(vals)

apply_btn = Gtk.Button(label="Apply & Close")
apply_btn.connect("clicked", lambda _: (commit_all(), Gtk.main_quit()))
grid.attach(apply_btn, 0, len(specs), 2, 1)

win.connect("destroy", Gtk.main_quit)
win.show_all()
Gtk.main()
PY
        ;;
esac
EOF

chmod +x "$BIN_DIR/hyprscroll-ctl"

# 3. Inject safe pcall(dofile, ...) Lua hooks into hyprland.lua (idempotent)
HYPRLAND_LUA="$HYPR_DIR/hyprland.lua"
touch "$HYPRLAND_LUA"
if ! grep -q "omarchy-hyprscroll-easyconfig:start" "$HYPRLAND_LUA"; then
    cat >> "$HYPRLAND_LUA" <<'EOF'

-- omarchy-hyprscroll-easyconfig:start
pcall(dofile, os.getenv("HOME") .. "/.config/hypr/hyprscroll-defaults.lua")
pcall(dofile, os.getenv("HOME") .. "/.config/hypr/hyprscroll-live.lua")
hl.window_rule({
  match = { title = "^(HyprScroll Settings)$" },
  float = true,
  center = true,
})
-- omarchy-hyprscroll-easyconfig:end
EOF
fi

# 4. Inject login persistence hook into autostart.lua (idempotent)
AUTOSTART_LUA="$HYPR_DIR/autostart.lua"
touch "$AUTOSTART_LUA"
if ! grep -q "omarchy-hyprscroll-easyconfig:start" "$AUTOSTART_LUA"; then
    cat >> "$AUTOSTART_LUA" <<'EOF'

-- omarchy-hyprscroll-easyconfig:start
hl.config({
  exec_once = {
    os.getenv("HOME") .. "/.local/bin/hyprscroll-ctl apply-live",
  },
})
-- omarchy-hyprscroll-easyconfig:end
EOF
fi


# 5. Merge menu entries into omarchy-menu.jsonc safely via Python
python3 - <<'PY'
import json, os, re

menu_path = os.path.expanduser("~/.config/omarchy/extensions/omarchy-menu.jsonc")
data = {}

if os.path.exists(menu_path) and os.path.getsize(menu_path) > 0:
    raw = open(menu_path, "r").read()
    cleaned = re.sub(r"//.*", "", raw)
    cleaned = re.sub(r",\s*([}\]])", r"\1", cleaned)
    try:
        data = json.loads(cleaned)
    except json.JSONDecodeError:
        os.rename(menu_path, menu_path + ".bak")
        data = {}

entries = {
    "trigger.hyprscroll": {
        "icon": "  ",
        "label": "HyprScroll"
    },
    "trigger.hyprscroll.toggle": {
        "icon": "  ",
        "label": "Toggle Auto-Scroll",
        "action": "~/.local/bin/hyprscroll-ctl toggle"
    },
    "trigger.hyprscroll.configgui": {
        "icon": "  ",
        "label": "Config Menu",
        "action": "~/.local/bin/hyprscroll-ctl gui"
    },
    "trigger.hyprscroll.reset": {
        "icon": "  ",
        "label": "Reset to Default",
        "action": "~/.local/bin/hyprscroll-ctl reset"
    },
    "trigger.hyprscroll.save": {
        "icon": "  ",
        "label": "Set as Default",
        "action": "~/.local/bin/hyprscroll-ctl save"
    }
}

data.update(entries)
with open(menu_path, "w") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
PY

# 6. Apply initial live state and reload Hyprland & Omarchy menu
"$BIN_DIR/hyprscroll-ctl" apply-live
hyprctl reload >/dev/null 2>&1 || true
command -v omarchy >/dev/null 2>&1 && omarchy menu refresh >/dev/null 2>&1 || true

echo "omarchy-hyprscroll-easyconfig installed! Open Super + Space -> Trigger -> HyprScroll."
