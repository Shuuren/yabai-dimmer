import AppKit
import YabaiDimmerCore

@MainActor
final class StatusItemController: NSObject {
    private let coordinator: DimmerCoordinator
    private var statusItem: NSStatusItem?
    private let menu = NSMenu()
    private let toggleItem = NSMenuItem(title: "Disable Dimming", action: #selector(toggleEnabled), keyEquivalent: "")

    init(coordinator: DimmerCoordinator) {
        self.coordinator = coordinator
        super.init()

        toggleItem.target = self
        menu.addItem(NSMenuItem(title: "Open Settings", action: #selector(openSettings), keyEquivalent: ","))
        menu.items.last?.target = self
        menu.addItem(toggleItem)
        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    func apply(state: DimmerCoordinator.SettingsState) {
        toggleItem.title = state.enabled ? "Disable Dimming" : "Enable Dimming"

        if state.showMenuBarIcon {
            ensureStatusItem()
        } else {
            tearDownStatusItem()
        }
    }

    private func ensureStatusItem() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "YD"
        item.menu = menu
        statusItem = item
    }

    private func tearDownStatusItem() {
        guard let statusItem else { return }
        NSStatusBar.system.removeStatusItem(statusItem)
        self.statusItem = nil
    }

    @objc private func openSettings() {
        coordinator.onShowSettingsRequested?()
    }

    @objc private func toggleEnabled() {
        coordinator.toggleEnabled()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
