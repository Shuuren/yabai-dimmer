import Foundation

public actor FileLogStore {
    private let directory: URL
    private let logFile: URL
    private let maxFileSizeBytes = 1_000_000

    public init(directory: URL = FileLocations.logsDirectory) {
        self.directory = directory
        self.logFile = directory.appendingPathComponent("YabaiDimmer.log")
    }

    public func append(_ entry: LogEntry) async {
        do {
            try ensureDirectory()
            try rotateIfNeeded()
            let line = try formattedLine(for: entry)
            if FileManager.default.fileExists(atPath: logFile.path) == false {
                try line.write(to: logFile, atomically: true, encoding: .utf8)
            } else {
                let handle = try FileHandle(forWritingTo: logFile)
                try handle.seekToEnd()
                try handle.write(contentsOf: Data(line.utf8))
                try handle.close()
            }
        } catch {
            // Logging sink failures are intentionally swallowed.
        }
    }

    private func ensureDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    private func rotateIfNeeded() throws {
        guard
            let attributes = try? FileManager.default.attributesOfItem(atPath: logFile.path),
            let size = attributes[.size] as? NSNumber,
            size.intValue > maxFileSizeBytes
        else {
            return
        }

        let rotated = directory.appendingPathComponent("YabaiDimmer.previous.log")
        try? FileManager.default.removeItem(at: rotated)
        try FileManager.default.moveItem(at: logFile, to: rotated)
    }

    private func formattedLine(for entry: LogEntry) throws -> String {
        let formatter = ISO8601DateFormatter()
        let metadata = entry.metadata
            .sorted(by: { $0.key < $1.key })
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")
        let suffix = metadata.isEmpty ? "" : " \(metadata)"
        return "\(formatter.string(from: entry.timestamp)) [\(entry.level.rawValue.uppercased())] [\(entry.category)] \(entry.message)\(suffix)\n"
    }
}

