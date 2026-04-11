import Foundation
import OSLog

public actor LogRouter {
    public static let shared = LogRouter()

    private let subsystem = "com.renshuuuu.yabaidimmer"
    private var sinks: [UUID: @Sendable (LogEntry) async -> Void] = [:]
    private var minimumLevel: LoggingLevel = .info

    public func setMinimumLevel(_ level: LoggingLevel) {
        minimumLevel = level
    }

    @discardableResult
    public func addSink(_ sink: @escaping @Sendable (LogEntry) async -> Void) -> UUID {
        let identifier = UUID()
        sinks[identifier] = sink
        return identifier
    }

    public func removeSink(_ identifier: UUID) {
        sinks[identifier] = nil
    }

    public func makeLogger(category: String) -> AppLogger {
        AppLogger(subsystem: subsystem, category: category, router: self)
    }

    fileprivate func record(_ entry: LogEntry) async {
        guard entry.level >= minimumLevel else { return }

        for sink in sinks.values {
            await sink(entry)
        }
    }
}

public final class AppLogger: @unchecked Sendable {
    private let category: String
    private let router: LogRouter
    private let logger: Logger

    fileprivate init(subsystem: String, category: String, router: LogRouter) {
        self.category = category
        self.router = router
        self.logger = Logger(subsystem: subsystem, category: category)
    }

    public func trace(_ message: String, metadata: [String: String] = [:]) {
        emit(level: .trace, message, metadata: metadata)
    }

    public func info(_ message: String, metadata: [String: String] = [:]) {
        emit(level: .info, message, metadata: metadata)
    }

    public func warning(_ message: String, metadata: [String: String] = [:]) {
        emit(level: .warning, message, metadata: metadata)
    }

    public func error(_ message: String, metadata: [String: String] = [:]) {
        emit(level: .error, message, metadata: metadata)
    }

    private func emit(level: LoggingLevel, _ message: String, metadata: [String: String]) {
        switch level {
        case .trace:
            logger.debug("\(message, privacy: .public)")
        case .info:
            logger.info("\(message, privacy: .public)")
        case .warning:
            logger.warning("\(message, privacy: .public)")
        case .error:
            logger.error("\(message, privacy: .public)")
        }

        let entry = LogEntry(level: level, category: category, message: message, metadata: metadata)
        Task {
            await router.record(entry)
        }
    }
}

public extension AppLogger {
    static func make(category: String, router: LogRouter = .shared) -> AppLogger {
        AppLogger(subsystem: "com.renshuuuu.yabaidimmer", category: category, router: router)
    }
}
