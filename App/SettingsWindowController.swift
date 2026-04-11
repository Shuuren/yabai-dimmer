import AppKit
import YabaiDimmerCore

@MainActor
final class SettingsWindowController: NSWindowController {
    private let coordinator: DimmerCoordinator
    private let diagnosticsController: DiagnosticsWindowController

    private let stateLabel = NSTextField(labelWithString: "State: Initializing…")
    private let accessibilityLabel = NSTextField(labelWithString: "Accessibility: Checking…")
    private let enableCheckbox = NSButton(checkboxWithTitle: "Enable dimming", target: nil, action: nil)
    private let dimValueLabel = NSTextField(labelWithString: "18%")
    private let dimSlider = NSSlider(value: 0.18, minValue: 0.0, maxValue: 0.9, target: nil, action: nil)
    private let grantAccessButton = NSButton(title: "Grant Accessibility", target: nil, action: nil)

    init(coordinator: DimmerCoordinator, diagnosticsController: DiagnosticsWindowController) {
        self.coordinator = coordinator
        self.diagnosticsController = diagnosticsController

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 360),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "YabaiDimmer"
        window.center()
        window.isReleasedWhenClosed = false

        super.init(window: window)

        buildInterface()
        coordinator.onSettingsStateChange = { [weak self] state in
            self?.apply(state: state)
        }
        apply(state: coordinator.settingsState())
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    func showSettingsWindow() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func buildInterface() {
        guard let window else { return }

        let contentView = NSView(frame: window.contentRect(forFrameRect: window.frame))
        contentView.translatesAutoresizingMaskIntoConstraints = false
        window.contentView = contentView

        let titleLabel = NSTextField(labelWithString: "YabaiDimmer Settings")
        titleLabel.font = .systemFont(ofSize: 22, weight: .semibold)

        stateLabel.font = .systemFont(ofSize: 13, weight: .medium)
        accessibilityLabel.textColor = .secondaryLabelColor

        enableCheckbox.target = self
        enableCheckbox.action = #selector(toggleEnabled)

        let dimLabel = NSTextField(labelWithString: "Dim amount")
        dimLabel.font = .systemFont(ofSize: 13, weight: .medium)

        dimSlider.isContinuous = true
        dimSlider.target = self
        dimSlider.action = #selector(dimSliderChanged)

        grantAccessButton.bezelStyle = .rounded
        grantAccessButton.target = self
        grantAccessButton.action = #selector(requestAccessibility)

        let reloadButton = makeButton(title: "Reload Config", action: #selector(reloadConfig))
        let openConfigButton = makeButton(title: "Open Config Folder", action: #selector(openConfigFolder))
        let openLogsButton = makeButton(title: "Open Logs Folder", action: #selector(openLogsFolder))
        let diagnosticsButton = makeButton(title: "Show Diagnostics", action: #selector(showDiagnostics))

        let dimRow = NSStackView(views: [dimLabel, NSView(), dimValueLabel])
        dimRow.orientation = .horizontal
        dimRow.alignment = .centerY

        let actionsRow = NSStackView(views: [reloadButton, openConfigButton, openLogsButton, diagnosticsButton])
        actionsRow.orientation = .horizontal
        actionsRow.spacing = 10
        actionsRow.alignment = .centerY

        let mainStack = NSStackView(views: [
            titleLabel,
            stateLabel,
            accessibilityLabel,
            grantAccessButton,
            separator(),
            enableCheckbox,
            dimRow,
            dimSlider,
            separator(),
            actionsRow
        ])
        mainStack.orientation = .vertical
        mainStack.alignment = .leading
        mainStack.spacing = 14
        mainStack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(mainStack)

        NSLayoutConstraint.activate([
            mainStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            mainStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            mainStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 24),
            mainStack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -24),
            dimSlider.widthAnchor.constraint(equalTo: mainStack.widthAnchor),
            grantAccessButton.leadingAnchor.constraint(equalTo: mainStack.leadingAnchor)
        ])
    }

    private func apply(state: DimmerCoordinator.SettingsState) {
        stateLabel.stringValue = "State: \(state.stateDescription)"
        accessibilityLabel.stringValue = state.accessibilityGranted
            ? "Accessibility: Granted"
            : "Accessibility: Required for dimming"
        enableCheckbox.state = state.enabled ? .on : .off
        dimSlider.doubleValue = state.opacity
        dimValueLabel.stringValue = "\(Int((state.opacity * 100).rounded()))%"
        grantAccessButton.isHidden = state.accessibilityGranted
    }

    private func makeButton(title: String, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        return button
    }

    private func separator() -> NSBox {
        let box = NSBox()
        box.boxType = .separator
        return box
    }

    @objc private func toggleEnabled() {
        coordinator.setEnabled(enableCheckbox.state == .on)
    }

    @objc private func dimSliderChanged() {
        coordinator.setDimOpacity(dimSlider.doubleValue)
    }

    @objc private func requestAccessibility() {
        coordinator.requestAccessibilityPrompt()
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

    @objc private func showDiagnostics() {
        coordinator.diagnosticsJSON { [weak self] text in
            self?.diagnosticsController.show(json: text)
        }
    }
}
