# Troubleshooting

## No dimming appears

- Confirm the app process is running and reopen it from Spotlight or `open -a YabaiDimmer` if the settings window is closed.
- Check `Grant Accessibility Permission…` in the menu.
- Inspect `~/Library/Application Support/YabaiDimmer/diagnostics.json`.
- Inspect logs in `~/Library/Logs/YabaiDimmer/`.

## Config changes do nothing

- Use `Reload config` from the menu or `ydimmerctl reload-config`.
- If the config is invalid, the app keeps the last known good config and records the failure in diagnostics.

## yabai hints are not showing up

- Make sure `ydimmerctl` is on your `PATH` or reference its full path in `yabairc`.
- Check diagnostics for `yabaiHintsAvailable`.

## Overlay seems stuck after a space change

- Use `ydimmerctl signal space_changed` once to test the transition suppression path.
- Check whether the front app is in the ignore list.
