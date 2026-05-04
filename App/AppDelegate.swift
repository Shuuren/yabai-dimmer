import AppKit
import YabaiDimmerCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let coordinator = DimmerCoordinator()
    private let diagnosticsController = DiagnosticsWindowController()
    private lazy var statusItemController = StatusItemController(coordinator: coordinator)
    private var settingsWindowController: SettingsWindowController?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator.onShowSettingsRequested = { [weak self] in
            self?.showSettings()
        }
        coordinator.onSettingsStateChange = { [weak self] state in
            self?.settingsWindowController?.update(state: state)
            self?.statusItemController.apply(state: state)
        }
        coordinator.onAccessibilityGuideRequested = { [weak self] in
            self?.settingsWindowController?.presentAccessibilityGuide()
        }

        coordinator.start()
        settingsWindowController = SettingsWindowController(
            coordinator: coordinator,
            diagnosticsController: diagnosticsController
        )
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func showSettings() {
        settingsWindowController?.showSettingsWindow()
        NSApp.activate(ignoringOtherApps: true)
    }
}
