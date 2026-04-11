import Foundation

public struct DiagnosticsSnapshot: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var stateDescription: String
    public var accessibilityGranted: Bool
    public var focusedWindow: FocusedWindowSnapshot?
    public var suppressionReasons: [SuppressionReason]
    public var configPath: String
    public var configValid: Bool
    public var configError: String?
    public var usingYabaiHints: Bool
    public var yabaiHintsAvailable: Bool
    public var lastYabaiHintAt: Date?
    public var displayCount: Int
    public var recentLogs: [LogEntry]

    public init(
        enabled: Bool = false,
        stateDescription: String = "disabled",
        accessibilityGranted: Bool = false,
        focusedWindow: FocusedWindowSnapshot? = nil,
        suppressionReasons: [SuppressionReason] = [],
        configPath: String,
        configValid: Bool = true,
        configError: String? = nil,
        usingYabaiHints: Bool = true,
        yabaiHintsAvailable: Bool = false,
        lastYabaiHintAt: Date? = nil,
        displayCount: Int = 0,
        recentLogs: [LogEntry] = []
    ) {
        self.enabled = enabled
        self.stateDescription = stateDescription
        self.accessibilityGranted = accessibilityGranted
        self.focusedWindow = focusedWindow
        self.suppressionReasons = suppressionReasons
        self.configPath = configPath
        self.configValid = configValid
        self.configError = configError
        self.usingYabaiHints = usingYabaiHints
        self.yabaiHintsAvailable = yabaiHintsAvailable
        self.lastYabaiHintAt = lastYabaiHintAt
        self.displayCount = displayCount
        self.recentLogs = recentLogs
    }
}

