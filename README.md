# omarchy-hyprscroll-easyconfig

An Omarchy menu extension and floating hover-scroll tuner for `hypr-autoscroll`.

## Features
- Adds **Trigger > HyprScroll** to the `Super + Space` menu.
- Floating GTK3 tuner where hovering over any input box adjusts its value with the scroll wheel (`±0.1` Sensitivity, `±0.005` Acceleration, `±100` Max Speed).
- **Two-tier persistence:** Your last applied values persist automatically across reboots, while **Set as Default** saves a personal baseline you can restore anytime with **Reset to Default**.

## Requirements
- [estebanhiram/hypr-autoscroll](https://github.com/estebanhiram/hypr-autoscroll)
- `python-gobject`, `gtk3`, `jq`

## Install
```bash
curl -fsSL https://github.com/NingyMD/omarchy-hyprscroll-easyconfig/releases/latest/download/install.sh | bash
```

## Uninstall
Resets `hypr-autoscroll` back to factory defaults (`4.0`) and removes all hooks and state files:
```bash
curl -fsSL https://github.com/NingyMD/omarchy-hyprscroll-easyconfig/releases/latest/download/uninstall.sh | bash
```

### Verify Complete Removal
After deleting the cloned folder, run this command in your terminal to confirm no files, config hooks, or menu entries remain on your system:

```bash
bash -c '
  files=(~/.local/bin/hyprscroll-ctl ~/.config/hypr/hyprscroll-defaults.lua ~/.config/hypr/hyprscroll-live.lua)
  configs=(~/.config/hypr/hyprland.lua ~/.config/hypr/autostart.lua ~/.config/omarchy/extensions/omarchy-menu.jsonc)
  found=0
  for f in "\({files[@]}"; do [ -e "\)f" ] && echo "LEFTOVER FILE: \$f" && found=1; done
  for c in "\${configs[@]}"; do [ -f "\(c" ] && grep -Eq "hyprscroll\vert{}trigger\.hyprscroll" "\)c" && echo "LEFTOVER CONFIG: \$c" && found=1; done
  [ "\$found" -eq 0 ] && echo "CLEAN: omarchy-hyprscroll-easyconfig is completely removed (Sens: \$(hyprctl -j hypr-autoscroll 2>/dev/null | jq -r ".sensitivity // \"N/A\""))."
'
```