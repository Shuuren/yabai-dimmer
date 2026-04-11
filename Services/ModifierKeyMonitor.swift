import AppKit
import Foundation

@MainActor
public final class ModifierKeyMonitor {
    public var onFunctionKeyChange: ((Bool) -> Void)?

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var isFunctionPressed = false

    public init() {}

    public func start() {
        let handler: (NSEvent) -> Void = { [weak self] event in
            let isPressed = event.modifierFlags.contains(.function)
            guard self?.isFunctionPressed != isPressed else { return }
            self?.isFunctionPressed = isPressed
            self?.onFunctionKeyChange?(isPressed)
        }

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: handler)
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { event in
            handler(event)
            return event
        }
    }

    public func stop() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
    }
}
