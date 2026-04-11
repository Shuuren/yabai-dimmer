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
    private let ignoreInputField = NSTextField(string: "")
    private let ignoreFocusedButton = NSButton(title: "Ignore focused app", target: nil, action: nil)
    private let ignoreRulesStack = NSStackView()
    private let ignoreHintLabel = NSTextField(labelWithString: "Exact bundle IDs only in the UI. Regex rules can still be edited in the config file.")
    private var currentIgnoreRules: [IgnoreRule] = []

    init(coordinator: DimmerCoordinator, diagnosticsController: DiagnosticsWindowController) {
        self.coordinator = coordinator
        self.diagnosticsController = diagnosticsController

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 520),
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

        ignoreInputField.placeholderString = "com.apple.finder"
        ignoreInputField.target = self
        ignoreInputField.action = #selector(addIgnoreRuleFromField)

        ignoreFocusedButton.bezelStyle = .rounded
        ignoreFocusedButton.target = self
        ignoreFocusedButton.action = #selector(ignoreFocusedApp)

        ignoreRulesStack.orientation = .vertical
        ignoreRulesStack.alignment = .leading
        ignoreRulesStack.spacing = 8

        ignoreHintLabel.textColor = .secondaryLabelColor
        ignoreHintLabel.lineBreakMode = .byWordWrapping
        ignoreHintLabel.maximumNumberOfLines = 0

        let reloadButton = makeButton(title: "Reload Config", action: #selector(reloadConfig))
        let openConfigButton = makeButton(title: "Open Config Folder", action: #selector(openConfigFolder))
        let openLogsButton = makeButton(title: "Open Logs Folder", action: #selector(openLogsFolder))
        let diagnosticsButton = makeButton(title: "Show Diagnostics", action: #selector(showDiagnostics))
        let addIgnoreButton = makeButton(title: "Add", action: #selector(addIgnoreRuleFromField))

        let dimRow = NSStackView(views: [dimLabel, NSView(), dimValueLabel])
        dimRow.orientation = .horizontal
        dimRow.alignment = .centerY

        let ignoreHeader = NSTextField(labelWithString: "Ignored apps")
        ignoreHeader.font = .systemFont(ofSize: 13, weight: .medium)

        let ignoreRow = NSStackView(views: [ignoreInputField, addIgnoreButton])
        ignoreRow.orientation = .horizontal
        ignoreRow.spacing = 10
        ignoreRow.alignment = .centerY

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
            ignoreHeader,
            ignoreFocusedButton,
            ignoreRow,
            ignoreHintLabel,
            ignoreRulesStack,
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
            grantAccessButton.leadingAnchor.constraint(equalTo: mainStack.leadingAnchor),
            ignoreRow.widthAnchor.constraint(equalTo: mainStack.widthAnchor),
            ignoreInputField.widthAnchor.constraint(greaterThanOrEqualToConstant: 260)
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
        currentIgnoreRules = state.ignoreRules
        ignoreFocusedButton.isEnabled = state.focusedBundleID != nil
        if let appName = state.focusedAppName, let bundleID = state.focusedBundleID {
            ignoreFocusedButton.title = "Ignore focused app: \(appName) (\(bundleID))"
        } else {
            ignoreFocusedButton.title = "Ignore focused app"
        }
        rebuildIgnoreRules()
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

    private func decodedIgnoreRule(from button: NSButton) -> IgnoreRule? {
        guard let pattern = button.identifier?.rawValue else { return nil }
        let type: IgnoreRule.RuleType = button.tag == 1 ? .bundleIdRegex : .bundleId
        return IgnoreRule(type: type, pattern: pattern)
    }

    private func rebuildIgnoreRules() {
        for view in ignoreRulesStack.arrangedSubviews {
            ignoreRulesStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        guard !currentIgnoreRules.isEmpty else {
            let emptyLabel = NSTextField(labelWithString: "No ignored apps configured.")
            emptyLabel.textColor = .secondaryLabelColor
            ignoreRulesStack.addArrangedSubview(emptyLabel)
            return
        }

        for rule in currentIgnoreRules {
            let kind = rule.type == .bundleId ? "Bundle ID" : "Regex"
            let label = NSTextField(labelWithString: "\(kind): \(rule.pattern)")
            label.lineBreakMode = .byTruncatingMiddle

            let removeButton = NSButton(title: "Remove", target: self, action: #selector(removeIgnoreRule(_:)))
            removeButton.bezelStyle = .rounded
            removeButton.identifier = NSUserInterfaceItemIdentifier(rule.pattern)
            removeButton.tag = rule.type == .bundleIdRegex ? 1 : 0

            let row = NSStackView(views: [label, NSView(), removeButton])
            row.orientation = .horizontal
            row.alignment = .centerY
            row.spacing = 10
            row.setHuggingPriority(.defaultLow, for: .horizontal)
            ignoreRulesStack.addArrangedSubview(row)
        }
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

    @objc private func addIgnoreRuleFromField() {
        let bundleID = ignoreInputField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !bundleID.isEmpty else { return }
        coordinator.addIgnoredBundleID(bundleID)
        ignoreInputField.stringValue = ""
    }

    @objc private func ignoreFocusedApp() {
        coordinator.addFocusedAppToIgnoreList()
    }

    @objc private func removeIgnoreRule(_ sender: NSButton) {
        guard let rule = decodedIgnoreRule(from: sender) else { return }
        coordinator.removeIgnoreRule(rule)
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
