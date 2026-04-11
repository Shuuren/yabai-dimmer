import Foundation

public struct AppConfig: Codable, Equatable, Sendable {
    public static let supportedSchemaVersion = 1

    public enum FocusMode: String, Codable, Sendable {
        case frontWindowOnly
    }

    public struct Suppressions: Codable, Equatable, Sendable {
        public var holdFnToSuspend: Bool
        public var hideDuringSpaceTransitions: Bool
        public var hideWhenNoFocusedWindow: Bool

        public init(
            holdFnToSuspend: Bool = true,
            hideDuringSpaceTransitions: Bool = true,
            hideWhenNoFocusedWindow: Bool = true
        ) {
            self.holdFnToSuspend = holdFnToSuspend
            self.hideDuringSpaceTransitions = hideDuringSpaceTransitions
            self.hideWhenNoFocusedWindow = hideWhenNoFocusedWindow
        }
    }

    public struct Integration: Codable, Equatable, Sendable {
        public var useAccessibility: Bool
        public var useYabaiHints: Bool

        public init(useAccessibility: Bool = true, useYabaiHints: Bool = true) {
            self.useAccessibility = useAccessibility
            self.useYabaiHints = useYabaiHints
        }
    }

    public struct Logging: Codable, Equatable, Sendable {
        public var level: LoggingLevel
        public var mirrorToFile: Bool

        public init(level: LoggingLevel = .info, mirrorToFile: Bool = true) {
            self.level = level
            self.mirrorToFile = mirrorToFile
        }
    }

    public var schemaVersion: Int
    public var enabled: Bool
    public var focusMode: FocusMode
    public var overlayStyle: OverlayStyle
    public var suppressions: Suppressions
    public var integration: Integration
    public var ignoreRules: [IgnoreRule]
    public var logging: Logging

    public init(
        schemaVersion: Int = AppConfig.supportedSchemaVersion,
        enabled: Bool = true,
        focusMode: FocusMode = .frontWindowOnly,
        overlayStyle: OverlayStyle = .defaultStyle,
        suppressions: Suppressions = .init(),
        integration: Integration = .init(),
        ignoreRules: [IgnoreRule] = [.init(type: .bundleId, pattern: "com.apple.finder")],
        logging: Logging = .init()
    ) {
        self.schemaVersion = schemaVersion
        self.enabled = enabled
        self.focusMode = focusMode
        self.overlayStyle = overlayStyle
        self.suppressions = suppressions
        self.integration = integration
        self.ignoreRules = ignoreRules
        self.logging = logging
    }

    public static let `default` = AppConfig()

    public func validated() throws -> AppConfig {
        guard schemaVersion == Self.supportedSchemaVersion else {
            throw ConfigError.unsupportedSchemaVersion(schemaVersion)
        }

        try overlayStyle.validate()

        for rule in ignoreRules {
            try rule.validate()
        }

        return self
    }

    public func shouldIgnore(bundleID: String) -> Bool {
        ignoreRules.contains(where: { $0.matches(bundleID: bundleID) })
    }

    public func prettyJSONData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}

public struct OverlayStyle: Codable, Equatable, Sendable {
    public var dimColorHex: String
    public var opacity: Double
    public var animationDurationMs: Int
    public var cutoutCornerRadius: Double
    public var cutoutInset: Double
    public var featherRadius: Double

    public init(
        dimColorHex: String = "#000000",
        opacity: Double = 0.18,
        animationDurationMs: Int = 120,
        cutoutCornerRadius: Double = 12,
        cutoutInset: Double = 0,
        featherRadius: Double = 8
    ) {
        self.dimColorHex = dimColorHex
        self.opacity = opacity
        self.animationDurationMs = animationDurationMs
        self.cutoutCornerRadius = cutoutCornerRadius
        self.cutoutInset = cutoutInset
        self.featherRadius = featherRadius
    }

    public static let defaultStyle = OverlayStyle()

    public func validate() throws {
        guard (0.0...0.9).contains(opacity) else {
            throw ConfigError.invalidOpacity(opacity)
        }

        guard (0...500).contains(animationDurationMs) else {
            throw ConfigError.invalidAnimationDuration(animationDurationMs)
        }

        guard dimColorHex.hasPrefix("#"), dimColorHex.count == 7 || dimColorHex.count == 9 else {
            throw ConfigError.invalidColorHex(dimColorHex)
        }
    }
}

public struct IgnoreRule: Codable, Hashable, Sendable {
    public enum RuleType: String, Codable, Sendable {
        case bundleId
        case bundleIdRegex
    }

    public var type: RuleType
    public var pattern: String

    public init(type: RuleType, pattern: String) {
        self.type = type
        self.pattern = pattern
    }

    public func validate() throws {
        if type == .bundleIdRegex {
            _ = try NSRegularExpression(pattern: pattern)
        }
    }

    public func matches(bundleID: String) -> Bool {
        switch type {
        case .bundleId:
            return bundleID == pattern
        case .bundleIdRegex:
            guard let regex = try? NSRegularExpression(pattern: pattern) else {
                return false
            }
            let range = NSRange(location: 0, length: bundleID.utf16.count)
            return regex.firstMatch(in: bundleID, options: [], range: range) != nil
        }
    }
}

