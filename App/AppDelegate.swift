import AppKit
import YabaiDimmerCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let coordinator = DimmerCoordinator()
    private var menuBarController: MenuBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBarController = MenuBarController(coordinator: coordinator)
        coordinator.start()
    }
}
