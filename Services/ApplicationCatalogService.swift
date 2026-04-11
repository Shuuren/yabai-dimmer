import AppKit
import Foundation

public struct AppCatalogEntry: Codable, Equatable, Hashable, Sendable {
    public var name: String
    public var bundleID: String
    public var path: String

    public init(name: String, bundleID: String, path: String) {
        self.name = name
        self.bundleID = bundleID
        self.path = path
    }
}

@MainActor
public final class ApplicationCatalogService {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func runningApplications() -> [AppCatalogEntry] {
        NSWorkspace.shared.runningApplications
            .compactMap { app in
                guard
                    app.activationPolicy != .prohibited,
                    let bundleID = app.bundleIdentifier,
                    let name = app.localizedName
                else {
                    return nil
                }

                return AppCatalogEntry(name: name, bundleID: bundleID, path: app.bundleURL?.path ?? "")
            }
            .sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            .uniqued()
    }

    public func installedApplications() -> [AppCatalogEntry] {
        let roots = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true)
        ]

        var results: [AppCatalogEntry] = []
        for root in roots where fileManager.fileExists(atPath: root.path) {
            let keys: Set<URLResourceKey> = [.isApplicationKey, .nameKey]
            let enumerator = fileManager.enumerator(
                at: root,
                includingPropertiesForKeys: Array(keys),
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )

            while let url = enumerator?.nextObject() as? URL {
                guard url.pathExtension == "app" else { continue }
                guard let bundle = Bundle(url: url), let bundleID = bundle.bundleIdentifier else { continue }
                let name = (try? url.resourceValues(forKeys: keys).name) ?? url.deletingPathExtension().lastPathComponent
                results.append(AppCatalogEntry(name: name, bundleID: bundleID, path: url.path))
            }
        }

        return results
            .sorted {
                if $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedSame {
                    return $0.bundleID.localizedCaseInsensitiveCompare($1.bundleID) == .orderedAscending
                }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            .uniqued()
    }
}

private extension Array where Element == AppCatalogEntry {
    func uniqued() -> [AppCatalogEntry] {
        var seen = Set<String>()
        return filter { entry in
            let key = "\(entry.bundleID)|\(entry.path)"
            return seen.insert(key).inserted
        }
    }
}
