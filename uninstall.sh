#!/usr/bin/env bash
set -euo pipefail

BIN_DIR="$HOME/.local/bin"
HYPR_DIR="$HOME/.config/hypr"
MENU_FILE="$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"

# 1. Reset running plugin to factory defaults before removing files
hyprctl hypr-autoscroll sensitivity 4.0 >/dev/null 2>&1 || true
hyprctl keyword plugin:hypr_autoscroll:sensitivity 4.0 >/dev/null 2>&1 || true
hyprctl keyword plugin:hypr_autoscroll:acceleration 1.075 >/dev/null 2>&1 || true
hyprctl keyword plugin:hypr_autoscroll:max_speed 1500.0 >/dev/null 2>&1 || true
[ -f "$HYPR_DIR/autoscroll-sensitivity" ] && echo "4.0" > "$HYPR_DIR/autoscroll-sensitivity"

# 2. Remove script and state files
rm -f "$BIN_DIR/hyprscroll-ctl"
rm -f "$HYPR_DIR/hyprscroll-defaults.lua"
rm -f "$HYPR_DIR/hyprscroll-live.lua"

# 3. Strip marker blocks from hyprland.lua and autostart.lua
for file in "$HYPR_DIR/hyprland.lua" "$HYPR_DIR/autostart.lua"; do
    if [ -f "$file" ]; then
        sed -i '/-- omarchy-hyprscroll-easyconfig:start/,/-- omarchy-hyprscroll-easyconfig:end/d' "$file"
    fi
done

# 4. Remove trigger.hyprscroll entries from omarchy-menu.jsonc
if [ -f "$MENU_FILE" ]; then
    python3 - <<'PY'
import json, os, re

menu_path = os.path.expanduser("~/.config/omarchy/extensions/omarchy-menu.jsonc")
raw = open(menu_path, "r").read()
cleaned = re.sub(r"//.*", "", raw)
cleaned = re.sub(r",\s*([}\]])", r"\1", cleaned)
try:
    data = json.loads(cleaned)
    data = {k: v for k, v in data.items() if not k.startswith("trigger.hyprscroll")}
    with open(menu_path, "w") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
except Exception:
    pass
PY
fi

# 5. Reload Hyprland & Omarchy menu
hyprctl reload >/dev/null 2>&1 || true
command -v omarchy >/dev/null 2>&1 && omarchy menu refresh >/dev/null 2>&1 || true

echo "omarchy-hyprscroll-easyconfig uninstalled and plugin settings reset to factory defaults (4.0)."

# 6. Verify everything is clean, then delete this repository folder and uninstall script
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ ! -e "$BIN_DIR/hyprscroll-ctl" ] && \
   [ ! -e "$HYPR_DIR/hyprscroll-defaults.lua" ] && \
   [ ! -e "$HYPR_DIR/hyprscroll-live.lua" ] && \
   ! grep -q "omarchy-hyprscroll-easyconfig" "$HYPR_DIR/hyprland.lua" 2>/dev/null && \
   ! grep -q "omarchy-hyprscroll-easyconfig" "$HYPR_DIR/autostart.lua" 2>/dev/null; then
    echo "omarchy-hyprscroll-easyconfig uninstalled and reset to factory defaults (4.0)."
    # Safety check: only delete if folder name matches the repo to prevent accidental rm -rf
    if [ "$(basename "$SCRIPT_DIR")" = "omarchy-hyprscroll-easyconfig" ]; then
        cd "$HOME" && rm -rf "$SCRIPT_DIR"
    else
        rm -f "${BASH_SOURCE[0]}"
    fi
else
    echo "Warning: Some files or config hooks could not be removed; keeping $SCRIPT_DIR."
fi
