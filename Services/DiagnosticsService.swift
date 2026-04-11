import Foundation

public actor DiagnosticsService {
    private let diagnosticsURL: URL
    private var snapshot: DiagnosticsSnapshot

    public init(diagnosticsURL: URL = FileLocations.diagnosticsFile) {
        self.diagnosticsURL = diagnosticsURL
        self.snapshot = DiagnosticsSnapshot(configPath: FileLocations.configFile.path)
    }

    public func update(
        enabled: Bool? = nil,
        stateDescription: String? = nil,
        accessibilityGranted: Bool? = nil,
        focusedWindow: FocusedWindowSnapshot? = nil,
        suppressionReasons: [SuppressionReason]? = nil,
        configValid: Bool? = nil,
        configError: String? = nil,
        usingYabaiHints: Bool? = nil,
        yabaiHintsAvailable: Bool? = nil,
        lastYabaiHintAt: Date? = nil,
        displayCount: Int? = nil
    ) async {
        if let enabled {
            snapshot.enabled = enabled
        }
        if let stateDescription {
            snapshot.stateDescription = stateDescription
        }
        if let accessibilityGranted {
            snapshot.accessibilityGranted = accessibilityGranted
        }
        if let suppressionReasons {
            snapshot.suppressionReasons = suppressionReasons
        }
        if let configValid {
            snapshot.configValid = configValid
        }
        if let configError {
            snapshot.configError = configError
        }
        if let usingYabaiHints {
            snapshot.usingYabaiHints = usingYabaiHints
        }
        if let yabaiHintsAvailable {
            snapshot.yabaiHintsAvailable = yabaiHintsAvailable
        }
        if let lastYabaiHintAt {
            snapshot.lastYabaiHintAt = lastYabaiHintAt
        }
        if let displayCount {
            snapshot.displayCount = displayCount
        }
        snapshot.focusedWindow = focusedWindow
        await persist()
    }

    public func record(_ entry: LogEntry) async {
        snapshot.recentLogs.append(entry)
        snapshot.recentLogs = Array(snapshot.recentLogs.suffix(20))
        await persist()
    }

    public func currentSnapshot() -> DiagnosticsSnapshot {
        snapshot
    }

    public func currentSnapshotJSON() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(snapshot)
        return String(decoding: data, as: UTF8.self)
    }

    private func persist() async {
        do {
            try FileManager.default.createDirectory(
                at: diagnosticsURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(snapshot)
            try data.write(to: diagnosticsURL, options: .atomic)
        } catch {
            // Diagnostics failures should not take down runtime paths.
        }
    }
}

