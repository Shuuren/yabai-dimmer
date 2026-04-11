import AppKit
import Carbon.HIToolbox
import YabaiDimmerCore

@MainActor
final class ShortcutRecorderWindowController: NSWindowController {
    private let instructionLabel = NSTextField(labelWithString: "Press the shortcut you want to use.")
    private let hintLabel = NSTextField(labelWithString: "Use at least one modifier key. Press Escape to cancel.")
    private let cancelButton = NSButton(title: "Cancel", target: nil, action: nil)

    private var localMonitor: Any?
    private var completion: ((ShortcutDescriptor?) -> Void)?

    init() {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 160),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        panel.title = "Record Shortcut"
        panel.isFloatingPanel = true
        panel.isReleasedWhenClosed = false

        super.init(window: panel)
        buildInterface()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    func present(from parent: NSWindow?, completion: @escaping (ShortcutDescriptor?) -> Void) {
        self.completion = completion
        startMonitoring()

        guard let window else { return }
        if let parent {
            parent.beginSheet(window)
        } else {
            showWindow(nil)
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func buildInterface() {
        guard let window else { return }

        let contentView = NSView(frame: window.contentRect(forFrameRect: window.frame))
        window.contentView = contentView

        instructionLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        hintLabel.textColor = .secondaryLabelColor
        hintLabel.maximumNumberOfLines = 0

        cancelButton.bezelStyle = .rounded
        cancelButton.target = self
        cancelButton.action = #selector(cancelCapture)

        let stack = NSStackView(views: [instructionLabel, hintLabel, cancelButton])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            stack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
    }

    private func startMonitoring() {
        stopMonitoring()
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == UInt16(kVK_Escape) {
                self.finish(with: nil)
                return nil
            }

            let modifiers = carbonModifiers(from: event.modifierFlags)
            guard modifiers != 0 else { return nil }
            let descriptor = ShortcutDescriptor(keyCode: UInt32(event.keyCode), carbonModifiers: modifiers)
            self.finish(with: descriptor)
            return nil
        }
    }

    private func stopMonitoring() {
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
    }

    private func finish(with descriptor: ShortcutDescriptor?) {
        stopMonitoring()
        let completion = self.completion
        self.completion = nil

        if let window, let parent = window.sheetParent {
            parent.endSheet(window)
        } else {
            close()
        }
        completion?(descriptor)
    }

    @objc private func cancelCapture() {
        finish(with: nil)
    }
}

private func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
    var modifiers: UInt32 = 0
    let normalized = flags.intersection(.deviceIndependentFlagsMask)
    if normalized.contains(.control) { modifiers |= UInt32(controlKey) }
    if normalized.contains(.option) { modifiers |= UInt32(optionKey) }
    if normalized.contains(.shift) { modifiers |= UInt32(shiftKey) }
    if normalized.contains(.command) { modifiers |= UInt32(cmdKey) }
    return modifiers
}
