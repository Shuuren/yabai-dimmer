# YabaiDimmer

`YabaiDimmer` is a macOS menu bar app that dims everything except the focused window using display overlays and Accessibility-driven focus tracking, with optional `yabai` hint integration.

## Targets

- `YabaiDimmer`: AppKit menu bar app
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

