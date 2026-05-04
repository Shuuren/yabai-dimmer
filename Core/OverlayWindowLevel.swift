import AppKit

public enum OverlayWindowLevel {
    public static let dimming = NSWindow.Level(rawValue: NSWindow.Level.normal.rawValue + 1)
}
