import Foundation
import Carbon.HIToolbox

public struct AppConfig: Codable, Equatable, Sendable {
    public static let supportedSchemaVersion = 1
    public static let defaultIgnoreRules: [IgnoreRule] = [
        .init(type: .bundleId, pattern: "com.apple.finder"),
        .init(type: .bundleId, pattern: "com.apple.Photos")
    ]

    public enum FocusMode: String, Codable, Sendable {
        case frontWindowOnly
        case allFrontWindowsOfActiveApp
    }

    public enum DisplayBehavior: String, Codable, Sendable {
        case dimOtherDisplays
        case highlightOtherDisplays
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

    public struct General: Codable, Equatable, Sendable {
        public var showMenuBarIcon: Bool
        public var launchAtLogin: Bool

        public init(showMenuBarIcon: Bool = false, launchAtLogin: Bool = false) {
            self.showMenuBarIcon = showMenuBarIcon
            self.launchAtLogin = launchAtLogin
        }
    }

    public struct Shortcuts: Codable, Equatable, Sendable {
        public var enabled: Bool
        public var toggle: ShortcutDescriptor?
        public var increaseIntensity: ShortcutDescriptor?
        public var decreaseIntensity: ShortcutDescriptor?

        public init(
            enabled: Bool = true,
            toggle: ShortcutDescriptor? = .toggleDefault,
            increaseIntensity: ShortcutDescriptor? = .increaseDefault,
            decreaseIntensity: ShortcutDescriptor? = .decreaseDefault
        ) {
            self.enabled = enabled
            self.toggle = toggle
            self.increaseIntensity = increaseIntensity
            self.decreaseIntensity = decreaseIntensity
        }

        private enum CodingKeys: String, CodingKey {
            case enabled
            case toggle
            case increaseIntensity
            case decreaseIntensity
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
            toggle = if container.contains(.toggle) {
                try container.decodeIfPresent(ShortcutDescriptor.self, forKey: .toggle)
            } else {
                .toggleDefault
            }
            increaseIntensity = if container.contains(.increaseIntensity) {
                try container.decodeIfPresent(ShortcutDescriptor.self, forKey: .increaseIntensity)
            } else {
                .increaseDefault
            }
            decreaseIntensity = if container.contains(.decreaseIntensity) {
                try container.decodeIfPresent(ShortcutDescriptor.self, forKey: .decreaseIntensity)
            } else {
                .decreaseDefault
            }
        }

        public func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(enabled, forKey: .enabled)
            try container.encode(toggle, forKey: .toggle)
            try container.encode(increaseIntensity, forKey: .increaseIntensity)
            try container.encode(decreaseIntensity, forKey: .decreaseIntensity)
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
    public var displayBehavior: DisplayBehavior
    public var overlayStyle: OverlayStyle
    public var suppressions: Suppressions
    public var integration: Integration
    public var general: General
    public var shortcuts: Shortcuts
    public var ignoreRules: [IgnoreRule]
    public var logging: Logging

    public init(
        schemaVersion: Int = AppConfig.supportedSchemaVersion,
        enabled: Bool = true,
        focusMode: FocusMode = .frontWindowOnly,
        displayBehavior: DisplayBehavior = .dimOtherDisplays,
        overlayStyle: OverlayStyle = .defaultStyle,
        suppressions: Suppressions = .init(),
        integration: Integration = .init(),
        general: General = .init(),
        shortcuts: Shortcuts = .init(),
        ignoreRules: [IgnoreRule] = AppConfig.defaultIgnoreRules,
        logging: Logging = .init()
    ) {
        self.schemaVersion = schemaVersion
        self.enabled = enabled
        self.focusMode = focusMode
        self.displayBehavior = displayBehavior
        self.overlayStyle = overlayStyle
        self.suppressions = suppressions
        self.integration = integration
        self.general = general
        self.shortcuts = shortcuts
        self.ignoreRules = ignoreRules
        self.logging = logging
    }

    public static let `default` = AppConfig()

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case enabled
        case focusMode
        case displayBehavior
        case overlayStyle
        case suppressions
        case integration
        case general
        case shortcuts
        case ignoreRules
        case logging
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? Self.supportedSchemaVersion
        enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        focusMode = try container.decodeIfPresent(FocusMode.self, forKey: .focusMode) ?? .frontWindowOnly
        displayBehavior = try container.decodeIfPresent(DisplayBehavior.self, forKey: .displayBehavior) ?? .dimOtherDisplays
        overlayStyle = try container.decodeIfPresent(OverlayStyle.self, forKey: .overlayStyle) ?? .defaultStyle
        suppressions = try container.decodeIfPresent(Suppressions.self, forKey: .suppressions) ?? .init()
        integration = try container.decodeIfPresent(Integration.self, forKey: .integration) ?? .init()
        general = try container.decodeIfPresent(General.self, forKey: .general) ?? .init()
        shortcuts = try container.decodeIfPresent(Shortcuts.self, forKey: .shortcuts) ?? .init()
        ignoreRules = try container.decodeIfPresent([IgnoreRule].self, forKey: .ignoreRules) ?? Self.defaultIgnoreRules
        logging = try container.decodeIfPresent(Logging.self, forKey: .logging) ?? .init()
    }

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
    public var animationDelayMs: Int
    public var cutoutCornerRadius: Double
    public var cutoutInset: Double
    public var featherRadius: Double

    public init(
        dimColorHex: String = "#000000",
        opacity: Double = 0.18,
        animationDurationMs: Int = 120,
        animationDelayMs: Int = 0,
        cutoutCornerRadius: Double = 12,
        cutoutInset: Double = 0,
        featherRadius: Double = 8
    ) {
        self.dimColorHex = dimColorHex
        self.opacity = opacity
        self.animationDurationMs = animationDurationMs
        self.animationDelayMs = animationDelayMs
        self.cutoutCornerRadius = cutoutCornerRadius
        self.cutoutInset = cutoutInset
        self.featherRadius = featherRadius
    }

    public static let defaultStyle = OverlayStyle()

    private enum CodingKeys: String, CodingKey {
        case dimColorHex
        case opacity
        case animationDurationMs
        case animationDelayMs
        case cutoutCornerRadius
        case cutoutInset
        case featherRadius
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dimColorHex = try container.decodeIfPresent(String.self, forKey: .dimColorHex) ?? "#000000"
        opacity = try container.decodeIfPresent(Double.self, forKey: .opacity) ?? 0.18
        animationDurationMs = try container.decodeIfPresent(Int.self, forKey: .animationDurationMs) ?? 120
        animationDelayMs = try container.decodeIfPresent(Int.self, forKey: .animationDelayMs) ?? 0
        cutoutCornerRadius = try container.decodeIfPresent(Double.self, forKey: .cutoutCornerRadius) ?? 12
        cutoutInset = try container.decodeIfPresent(Double.self, forKey: .cutoutInset) ?? 0
        featherRadius = try container.decodeIfPresent(Double.self, forKey: .featherRadius) ?? 8
    }

    public func validate() throws {
        guard (0.0...1.0).contains(opacity) else {
            throw ConfigError.invalidOpacity(opacity)
        }

        guard (0...500).contains(animationDurationMs) else {
            throw ConfigError.invalidAnimationDuration(animationDurationMs)
        }

        guard (0...3000).contains(animationDelayMs) else {
            throw ConfigError.invalidAnimationDelay(animationDelayMs)
        }

        guard dimColorHex.hasPrefix("#"), dimColorHex.count == 7 || dimColorHex.count == 9 else {
            throw ConfigError.invalidColorHex(dimColorHex)
        }
    }
}

public struct ShortcutDescriptor: Codable, Equatable, Hashable, Sendable {
    public var keyCode: UInt32
    public var carbonModifiers: UInt32

    public init(keyCode: UInt32, carbonModifiers: UInt32) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
    }

    public static let toggleDefault = ShortcutDescriptor(
        keyCode: UInt32(kVK_ANSI_H),
        carbonModifiers: UInt32(cmdKey | optionKey | controlKey | shiftKey)
    )
    public static let increaseDefault = ShortcutDescriptor(
        keyCode: UInt32(kVK_ANSI_Equal),
        carbonModifiers: UInt32(cmdKey | optionKey | controlKey | shiftKey)
    )
    public static let decreaseDefault = ShortcutDescriptor(
        keyCode: UInt32(kVK_ANSI_Minus),
        carbonModifiers: UInt32(cmdKey | optionKey | controlKey | shiftKey)
    )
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
