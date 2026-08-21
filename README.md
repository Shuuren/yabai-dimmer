# YabaiDimmer

`YabaiDimmer` is a macOS accessory app that dims everything except the focused window using display overlays and Accessibility-driven focus tracking, with optional `yabai` hint integration.

![YabaiDimmer focused-window dimming](https://raw.githubusercontent.com/Shuuren/yabai-dimmer/main/assets/yabai-dimmer.jpg)

The visual direction is driven by HazeOver's focused-window dimming idea, brought to yabai-managed windows.

Status: core dimming works in local testing, including a HazeOver-style behind-window overlay path. Not every setting, edge case, or macOS/window-manager combination has been fully tested.

## Targets

- `YabaiDimmer`: AppKit accessory app with a settings window
- `ydimmerctl`: CLI bridge for `yabai` signals and local control
- `YabaiDimmerCore`: shared models and services
- `YabaiDimmerTests`: unit tests

## Build

```bash
cd /Users/renshuuuu/Projects/yabai-dimmer
xcodegen generate
xcodebuild -project YabaiDimmer.xcodeproj -scheme YabaiDimmer -configuration Debug build
```

## Runtime files

- Config: `~/Library/Application Support/YabaiDimmer/config.json`
- Last good config: `~/Library/Application Support/YabaiDimmer/last-good-config.json`
- Diagnostics: `~/Library/Application Support/YabaiDimmer/diagnostics.json`
- Logs: `~/Library/Logs/YabaiDimmer/`

See [setup](docs/setup.md), [yabai integration](docs/yabai-integration.md), and [troubleshooting](docs/troubleshooting.md).

## License

MIT
