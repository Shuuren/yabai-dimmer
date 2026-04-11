import Foundation

public enum ConfigError: Error, Sendable, LocalizedError {
    case unsupportedSchemaVersion(Int)
    case invalidOpacity(Double)
    case invalidAnimationDuration(Int)
    case invalidAnimationDelay(Int)
    case invalidColorHex(String)
    case invalidRegex(String)
    case unreadableConfig(URL, String)

    public var errorDescription: String? {
        switch self {
        case let .unsupportedSchemaVersion(version):
            "Unsupported schema version: \(version)"
        case let .invalidOpacity(value):
            "Overlay opacity must be between 0.0 and 1.0, got \(value)"
        case let .invalidAnimationDuration(value):
            "Animation duration must be between 0 and 500 ms, got \(value)"
        case let .invalidAnimationDelay(value):
            "Animation delay must be between 0 and 3000 ms, got \(value)"
        case let .invalidColorHex(value):
            "Color hex must be #RRGGBB or #RRGGBBAA, got \(value)"
        case let .invalidRegex(pattern):
            "Invalid regex ignore rule: \(pattern)"
        case let .unreadableConfig(url, reason):
            "Unable to read config at \(url.path): \(reason)"
        }
    }
}

public enum AccessibilityError: Error, Sendable, LocalizedError {
    case permissionDenied
    case missingFocusedApplication
    case missingFocusedWindow
    case attributeFailure(String)
    case observerFailure(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            "Accessibility permission has not been granted."
        case .missingFocusedApplication:
            "Unable to resolve the frontmost application."
        case .missingFocusedWindow:
            "Unable to resolve the focused window."
        case let .attributeFailure(message):
            "Accessibility attribute failure: \(message)"
        case let .observerFailure(message):
            "Accessibility observer failure: \(message)"
        }
    }
}

public enum OverlayError: Error, Sendable, LocalizedError {
    case invalidColor(String)
    case missingScreen(String)

    public var errorDescription: String? {
        switch self {
        case let .invalidColor(hex):
            "Unable to parse overlay color: \(hex)"
        case let .missingScreen(identifier):
            "Unable to locate screen for display id \(identifier)"
        }
    }
}

public enum YabaiBridgeError: Error, Sendable, LocalizedError {
    case malformedPayload
    case unsupportedCommand(String)
    case sendFailure(String)

    public var errorDescription: String? {
        switch self {
        case .malformedPayload:
            "Malformed yabai bridge payload."
        case let .unsupportedCommand(command):
            "Unsupported ydimmerctl command: \(command)"
        case let .sendFailure(reason):
            "Unable to send yabai bridge message: \(reason)"
        }
    }
}
