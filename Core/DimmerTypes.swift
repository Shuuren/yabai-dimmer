import CoreGraphics
import Foundation

public struct FocusedWindowSnapshot: Codable, Equatable, Sendable {
    public var id: Int?
    public var pid: Int32
    public var bundleID: String
    public var appName: String
    public var frame: CGRect
    public var timestamp: Date

    public init(
        id: Int? = nil,
        pid: Int32,
        bundleID: String,
        appName: String,
        frame: CGRect,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.pid = pid
        self.bundleID = bundleID
        self.appName = appName
        self.frame = frame
        self.timestamp = timestamp
    }
}

public struct DisplaySnapshot: Codable, Equatable, Sendable {
    public var identifier: String
    public var frame: CGRect
    public var visibleFrame: CGRect

    public init(identifier: String, frame: CGRect, visibleFrame: CGRect) {
        self.identifier = identifier
        self.frame = frame
        self.visibleFrame = visibleFrame
    }
}

public enum SuppressionReason: String, Codable, CaseIterable, Sendable {
    case ignoredApp
    case paused
    case fnHeld
    case missingFocusedWindow
    case accessibilityUnavailable
    case spaceTransition
}

public enum DimmerState: Equatable, Sendable {
    case disabled
    case suppressed(Set<SuppressionReason>)
    case active
}

public enum YabaiHintEvent: String, Codable, CaseIterable, Sendable {
    case windowFocused = "window_focused"
    case windowMoved = "window_moved"
    case windowResized = "window_resized"
    case windowDestroyed = "window_destroyed"
    case spaceChanged = "space_changed"
    case displayChanged = "display_changed"
}

public struct OverlayPlan: Equatable, Sendable {
    public var display: DisplaySnapshot
    public var cutout: CGRect?
    public var hidden: Bool

    public init(display: DisplaySnapshot, cutout: CGRect?, hidden: Bool) {
        self.display = display
        self.cutout = cutout
        self.hidden = hidden
    }
}

public struct StateEvaluation: Equatable, Sendable {
    public var state: DimmerState
    public var shouldHideOverlays: Bool
    public var dimAllDisplays: Bool
    public var reasons: Set<SuppressionReason>

    public init(
        state: DimmerState,
        shouldHideOverlays: Bool,
        dimAllDisplays: Bool,
        reasons: Set<SuppressionReason> = []
    ) {
        self.state = state
        self.shouldHideOverlays = shouldHideOverlays
        self.dimAllDisplays = dimAllDisplays
        self.reasons = reasons
    }
}

