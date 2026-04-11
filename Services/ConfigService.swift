import Foundation

@MainActor
public final class ConfigService {
    public private(set) var currentConfig: AppConfig = .default
    public private(set) var lastError: Error?
    public var onConfigChange: ((AppConfig) -> Void)?

    private let log: AppLogger
    private let diagnostics: DiagnosticsService
    private let fileManager: FileManager
    private var source: DispatchSourceFileSystemObject?
    private var watchedDescriptor: CInt = -1

    public init(
        logRouter: LogRouter = .shared,
        diagnostics: DiagnosticsService,
        fileManager: FileManager = .default
    ) {
        self.log = AppLogger.make(category: "config", router: logRouter)
        self.diagnostics = diagnostics
        self.fileManager = fileManager
    }

    deinit {
        source?.cancel()
        if watchedDescriptor >= 0 {
            close(watchedDescriptor)
        }
    }

    public func start() async {
        do {
            try ensureRuntimeDirectories()
            try ensureDefaultConfigFile()
            try reloadFromDisk()
            startWatchingConfig()
        } catch {
            lastError = error
            log.error("Failed to start config service", metadata: ["error": error.localizedDescription])
            await diagnostics.update(configValid: false, configError: error.localizedDescription)
        }
    }

    public func reloadFromDisk() throws {
        do {
            let data = try Data(contentsOf: FileLocations.configFile)
            let decoded = try JSONDecoder().decode(AppConfig.self, from: data)
            let validated = try decoded.validated()
            currentConfig = validated
            lastError = nil
            try saveLastGoodConfig(validated)
            Task {
                await LogRouter.shared.setMinimumLevel(validated.logging.level)
                await diagnostics.update(
                    configValid: true,
                    configError: nil,
                    usingYabaiHints: validated.integration.useYabaiHints
                )
            }
            onConfigChange?(validated)
            log.info("Loaded config", metadata: ["path": FileLocations.configFile.path])
        } catch {
            lastError = error
            let fallback = try? loadLastGoodConfig()
            if let fallback {
                currentConfig = fallback
                onConfigChange?(fallback)
            }
            log.error("Failed to load config", metadata: ["error": error.localizedDescription])
            Task {
                await diagnostics.update(configValid: false, configError: error.localizedDescription)
            }
            throw error
        }
    }

    public func currentConfigJSON() throws -> String {
        let data = try currentConfig.prettyJSONData()
        return String(decoding: data, as: UTF8.self)
    }

    private func ensureRuntimeDirectories() throws {
        try fileManager.createDirectory(at: FileLocations.appSupportDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: FileLocations.logsDirectory, withIntermediateDirectories: true)
    }

    private func ensureDefaultConfigFile() throws {
        guard fileManager.fileExists(atPath: FileLocations.configFile.path) == false else {
            return
        }

        try AppConfig.default.prettyJSONData().write(to: FileLocations.configFile, options: .atomic)
    }

    private func saveLastGoodConfig(_ config: AppConfig) throws {
        let data = try config.prettyJSONData()
        try data.write(to: FileLocations.lastGoodConfigFile, options: .atomic)
    }

    private func loadLastGoodConfig() throws -> AppConfig {
        let data = try Data(contentsOf: FileLocations.lastGoodConfigFile)
        return try JSONDecoder().decode(AppConfig.self, from: data).validated()
    }

    private func startWatchingConfig() {
        source?.cancel()
        if watchedDescriptor >= 0 {
            close(watchedDescriptor)
        }

        watchedDescriptor = open(FileLocations.configFile.path, O_EVTONLY)
        guard watchedDescriptor >= 0 else {
            log.warning("Unable to watch config file", metadata: ["path": FileLocations.configFile.path])
            return
        }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: watchedDescriptor,
            eventMask: [.write, .rename, .delete],
            queue: DispatchQueue.main
        )

        source.setEventHandler { [weak self] in
            guard let self else { return }
            do {
                try self.reloadFromDisk()
            } catch {
                // Error already logged in reloadFromDisk.
            }
        }

        source.setCancelHandler { [watchedDescriptor] in
            if watchedDescriptor >= 0 {
                close(watchedDescriptor)
            }
        }

        self.source = source
        source.resume()
    }
}
