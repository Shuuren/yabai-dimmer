import AppKit
import YabaiDimmerCore

@MainActor
final class MenuBarController: NSObject {
    private let coordinator: DimmerCoordinator
    private let statusItem: NSStatusItem
    private let diagnosticsController = DiagnosticsWindowController()

    private let stateItem = NSMenuItem(title: "State: Initializing…", action: nil, keyEquivalent: "")
    private let accessItem = NSMenuItem(title: "Grant Accessibility Permission…", action: nil, keyEquivalent: "")
    private let enableItem = NSMenuItem(title: "Disable", action: nil, keyEquivalent: "")

    init(coordinator: DimmerCoordinator) {
        self.coordinator = coordinator
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        if let button = statusItem.button {
            button.title = "YD"
        }

        let menu = NSMenu()
        statusItem.menu = menu

        stateItem.isEnabled = false
        menu.addItem(stateItem)
        menu.addItem(.separator())

        enableItem.target = self
        enableItem.action = #selector(toggleEnabled)
        menu.addItem(enableItem)

        let pauseItem = NSMenuItem(title: "Pause for 5 minutes", action: #selector(pause), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)

        let reloadItem = NSMenuItem(title: "Reload config", action: #selector(reloadConfig), keyEquivalent: "")
        reloadItem.target = self
        menu.addItem(reloadItem)

        let openConfigItem = NSMenuItem(title: "Open config folder", action: #selector(openConfigFolder), keyEquivalent: "")
        openConfigItem.target = self
        menu.addItem(openConfigItem)

        let openLogsItem = NSMenuItem(title: "Open logs folder", action: #selector(openLogsFolder), keyEquivalent: "")
        openLogsItem.target = self
        menu.addItem(openLogsItem)

        accessItem.target = self
        accessItem.action = #selector(requestAccessibility)
        menu.addItem(accessItem)

        let diagnosticsItem = NSMenuItem(title: "Show diagnostics", action: #selector(showDiagnostics), keyEquivalent: "")
        diagnosticsItem.target = self
        menu.addItem(diagnosticsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        coordinator.onMenuStateChange = { [weak self] state in
            self?.apply(state: state)
        }
        apply(state: coordinator.menuState())
    }

    @objc private func toggleEnabled() {
        coordinator.setEnabled(!coordinator.menuState().enabled)
    }

    @objc private func pause() {
        coordinator.pauseForFiveMinutes()
    }

    @objc private func reloadConfig() {
        coordinator.reloadConfig()
    }

    @objc private func openConfigFolder() {
        coordinator.openConfigFolder()
    }

    @objc private func openLogsFolder() {
        coordinator.openLogsFolder()
    }

    @objc private func requestAccessibility() {
        coordinator.requestAccessibilityPrompt()
    }

    @objc private func showDiagnostics() {
        coordinator.diagnosticsJSON { [weak self] text in
            self?.diagnosticsController.show(json: text)
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func apply(state: DimmerCoordinator.MenuState) {
        stateItem.title = "State: \(state.stateDescription)"
        enableItem.title = state.enabled ? "Disable" : "Enable"
        accessItem.title = state.accessibilityGranted ? "Accessibility: Granted" : "Grant Accessibility Permission…"
        accessItem.isEnabled = !state.accessibilityGranted
    }
}
