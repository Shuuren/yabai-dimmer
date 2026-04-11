#!/usr/bin/env bash
set -euo pipefail

APP_PATH="${1:-$HOME/Applications/YabaiDimmer.app}"
EXECUTABLE="$APP_PATH/Contents/MacOS/YabaiDimmer"
PLIST_PATH="$HOME/Library/LaunchAgents/com.renshuuuu.yabaidimmer.plist"

if [[ ! -x "$EXECUTABLE" ]]; then
  echo "error: expected executable at $EXECUTABLE" >&2
  exit 1
fi

mkdir -p "$(dirname "$PLIST_PATH")"

cat >"$PLIST_PATH" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.renshuuuu.yabaidimmer</string>
  <key>ProgramArguments</key>
  <array>
    <string>$EXECUTABLE</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <false/>
</dict>
</plist>
PLIST

launchctl unload "$PLIST_PATH" >/dev/null 2>&1 || true
launchctl load "$PLIST_PATH"
echo "Installed LaunchAgent at $PLIST_PATH"

