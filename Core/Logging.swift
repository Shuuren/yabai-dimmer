import Foundation

public enum LoggingLevel: String, Codable, Comparable, CaseIterable, Sendable {
    case trace
    case info
    case warning
    case error

    public static func < (lhs: LoggingLevel, rhs: LoggingLevel) -> Bool {
        lhs.rank < rhs.rank
    }

    private var rank: Int {
        switch self {
        case .trace: 0
        case .info: 1
        case .warning: 2
        case .error: 3
        }
    }
}

public struct LogEntry: Codable, Equatable, Sendable {
    public var timestamp: Date
    public var level: LoggingLevel
    public var category: String
    public var message: String
    public var metadata: [String: String]

    public init(
        timestamp: Date = Date(),
        level: LoggingLevel,
        category: String,
        message: String,
        metadata: [String: String] = [:]
    ) {
        self.timestamp = timestamp
        self.level = level
        self.category = category
        self.message = message
        self.metadata = metadata
    }
}

