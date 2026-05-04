import CoreGraphics
import Foundation

public struct WindowSnapshot: Codable, Equatable, Sendable {
    public var id: Int?
    public var frame: CGRect
    public var title: String?
    public var role: String?
    public var subrole: String?
    public var layer: Int?
    public var isOnScreen: Bool
    public var zOrderIndex: Int?

    public init(
        id: Int? = nil,
        frame: CGRect,
        title: String? = nil,
        role: String? = nil,
        subrole: String? = nil,
        layer: Int? = nil,
        isOnScreen: Bool = true,
        zOrderIndex: Int? = nil
    ) {
        self.id = id
        self.frame = frame
        self.title = title
        self.role = role
        self.subrole = subrole
        self.layer = layer
        self.isOnScreen = isOnScreen
        self.zOrderIndex = zOrderIndex
    }

    public var area: CGFloat {
        frame.width * frame.height
    }

    public var isLikelyAuxiliary: Bool {
        let normalizedSubrole = subrole?.lowercased() ?? ""
        let normalizedTitle = title?.lowercased() ?? ""
        if let layer, layer != 0 {
            return true
        }
        if normalizedSubrole.contains("floating") ||
            normalizedSubrole.contains("dialog") ||
            normalizedSubrole.contains("popover") ||
            normalizedSubrole.contains("system") {
            return true
        }
        if normalizedTitle.contains("picture in picture") || normalizedTitle == "pip" {
            return true
        }
        return false
    }

    public func isLikelyAuxiliary(relativeTo window: WindowSnapshot) -> Bool {
        guard !frame.isEmpty, !frame.isNull, !window.frame.isEmpty, !window.frame.isNull else {
            return false
        }
        guard area < window.area * 0.55 else {
            return false
        }
        let center = CGPoint(x: frame.midX, y: frame.midY)
        return window.frame.contains(center)
    }

    public func representsSameWindow(as window: WindowSnapshot) -> Bool {
        if let id, let otherID = window.id {
            return id == otherID
        }
        return frame.equalTo(window.frame)
    }
}

public struct FocusedWindowSnapshot: Codable, Equatable, Sendable {
    public var id: Int?
    public var pid: Int32
    public var bundleID: String
    public var appName: String
    public var frame: CGRect
    public var title: String?
    public var role: String?
    public var subrole: String?
    public var layer: Int?
    public var appWindows: [WindowSnapshot]
    public var timestamp: Date
    public var zOrderIndex: Int?

    public init(
        id: Int? = nil,
        pid: Int32,
        bundleID: String,
        appName: String,
        frame: CGRect,
        title: String? = nil,
        role: String? = nil,
        subrole: String? = nil,
        layer: Int? = nil,
        appWindows: [WindowSnapshot] = [],
        timestamp: Date = Date(),
        zOrderIndex: Int? = nil
    ) {
        self.id = id
        self.pid = pid
        self.bundleID = bundleID
        self.appName = appName
        self.frame = frame
        self.title = title
        self.role = role
        self.subrole = subrole
        self.layer = layer
        self.appWindows = appWindows
        self.timestamp = timestamp
        self.zOrderIndex = zOrderIndex
    }

    public var primaryWindow: WindowSnapshot {
        WindowSnapshot(
            id: id,
            frame: frame,
            title: title,
            role: role,
            subrole: subrole,
            layer: layer,
            zOrderIndex: zOrderIndex
        )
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
    public var cutouts: [CGRect]
    public var hidden: Bool
    public var relativeWindowID: Int?

    public init(display: DisplaySnapshot, cutouts: [CGRect], hidden: Bool, relativeWindowID: Int? = nil) {
        self.display = display
        self.cutouts = cutouts
        self.hidden = hidden
        self.relativeWindowID = relativeWindowID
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
