import Foundation

public enum FileLocations {
    public static let appSupportDirectory: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/YabaiDimmer", isDirectory: true)
    }()

    public static let configFile = appSupportDirectory.appendingPathComponent("config.json")
    public static let lastGoodConfigFile = appSupportDirectory.appendingPathComponent("last-good-config.json")
    public static let diagnosticsFile = appSupportDirectory.appendingPathComponent("diagnostics.json")

    public static let logsDirectory: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/YabaiDimmer", isDirectory: true)
    }()

    public static let launchAgentFile: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/com.renshuuuu.yabaidimmer.plist")
    }()
}

