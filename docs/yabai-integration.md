# yabai Integration

`YabaiDimmer` works without `yabai`, but accepts hint notifications from the bundled `ydimmerctl` CLI for faster refreshes around focus and space changes.

## Example `yabairc`

Add signal hooks like these after starting `YabaiDimmer`:

```bash
yabai -m signal --add event=window_focused action="ydimmerctl signal window_focused --window-id \$YABAI_WINDOW_ID"
yabai -m signal --add event=window_moved action="ydimmerctl signal window_moved --window-id \$YABAI_WINDOW_ID"
yabai -m signal --add event=window_resized action="ydimmerctl signal window_resized --window-id \$YABAI_WINDOW_ID"
yabai -m signal --add event=window_destroyed action="ydimmerctl signal window_destroyed --window-id \$YABAI_WINDOW_ID"
yabai -m signal --add event=space_changed action="ydimmerctl signal space_changed"
yabai -m signal --add event=display_changed action="ydimmerctl signal display_changed"
```

## Manual control

```bash
ydimmerctl status
ydimmerctl reload-config
ydimmerctl enable
ydimmerctl disable
ydimmerctl pause --seconds 300
```

If `yabai` is not running or no hints are sent, `YabaiDimmer` continues in Accessibility-only mode.

