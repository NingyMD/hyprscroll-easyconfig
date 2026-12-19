# HyprScroll EasyConfig

An Omarchy shell menu plugin and hover-scroll tuner for `hypr-autoscroll`.

## Features
- Adds **HyprScroll** controls directly inside the Omarchy menu.
- Hover over **Sensitivity** (`±0.1`), **Acceleration** (`±0.005`), or **Max Speed** (`±100`) and scroll the mouse wheel to adjust values live.
- **Two-tier persistence:** Your last applied settings persist across restarts, while **Set as Default** saves a personal baseline you can restore anytime with **Reset to Default**.

## Requirements
- [estebanhiram/hypr-autoscroll](https://github.com/estebanhiram/hypr-autoscroll)
- Omarchy 4.6+

## Install
```bash
omarchy plugin add https://github.com/NingyMD/hyprscroll-easyconfig.git --enable
omarchy restart shell
```

## Updating
```bash
omarchy plugin update io.github.ningymd.hyprscroll-easyconfig
omarchy restart shell
```

## Remove
```bash
omarchy plugin remove io.github.ningymd.hyprscroll-easyconfig
omarchy restart shell
hyprctl hypr-autoscroll sensitivity 4.0
```