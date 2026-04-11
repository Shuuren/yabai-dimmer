# Setup

## Build

```bash
cd /Users/renshuuuu/Projects/yabai-dimmer
xcodegen generate
xcodebuild -project YabaiDimmer.xcodeproj -scheme YabaiDimmer -configuration Debug build
```

## Run

Launch the built `YabaiDimmer.app`. The app runs as a menu bar item named `YD`.

## Accessibility

`YabaiDimmer` requires Accessibility permission for focused-window tracking. If permission is missing, overlays stay disabled and the menu shows a prompt item to request access.

## Runtime files

- Config: `~/Library/Application Support/YabaiDimmer/config.json`
- Last good config: `~/Library/Application Support/YabaiDimmer/last-good-config.json`
- Diagnostics: `~/Library/Application Support/YabaiDimmer/diagnostics.json`
- Logs: `~/Library/Logs/YabaiDimmer/`

## Launch at login

Install the LaunchAgent after placing the app bundle somewhere stable:

```bash
./Scripts/install-launch-agent.sh ~/Applications/YabaiDimmer.app
```

