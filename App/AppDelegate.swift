import AppKit
import YabaiDimmerCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let coordinator = DimmerCoordinator()
    private let diagnosticsController = DiagnosticsWindowController()
    private var settingsWindowController: SettingsWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator.start()
        settingsWindowController = SettingsWindowController(
            coordinator: coordinator,
            diagnosticsController: diagnosticsController
        )
        settingsWindowController?.showSettingsWindow()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsWindowController?.showSettingsWindow()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
