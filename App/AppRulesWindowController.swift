import AppKit
import YabaiDimmerCore

@MainActor
final class AppRulesWindowController: NSWindowController {
    private let coordinator: DimmerCoordinator

    private let runningAppsPopup = NSPopUpButton()
    private let installedAppsPopup = NSPopUpButton()
    private let manualField = NSTextField(string: "")
    private let ignoreRulesStack = NSStackView()

    private var runningApps: [AppCatalogEntry] = []
    private var installedApps: [AppCatalogEntry] = []
    private var ignoreRules: [IgnoreRule] = []

    init(coordinator: DimmerCoordinator) {
        self.coordinator = coordinator

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 460),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "App Rules"
        window.isReleasedWhenClosed = false

        super.init(window: window)
        buildInterface()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    func present(from parent: NSWindow?, ignoreRules: [IgnoreRule]) {
        self.ignoreRules = ignoreRules
        reloadCatalogs()
        rebuildIgnoreRules()

        guard let window else { return }
        if let parent {
            parent.beginSheet(window)
        } else {
            showWindow(nil)
            window.makeKeyAndOrderFront(nil)
        }
    }

    private func buildInterface() {
        guard let window else { return }

        let contentView = NSView(frame: window.contentRect(forFrameRect: window.frame))
        window.contentView = contentView

        let titleLabel = NSTextField(labelWithString: "Ignore apps")
        titleLabel.font = .systemFont(ofSize: 20, weight: .semibold)

        let runningLabel = NSTextField(labelWithString: "Currently open apps")
        runningLabel.font = .systemFont(ofSize: 13, weight: .medium)

        let installedLabel = NSTextField(labelWithString: "Applications folder")
        installedLabel.font = .systemFont(ofSize: 13, weight: .medium)

        let manualLabel = NSTextField(labelWithString: "Manual bundle ID")
        manualLabel.font = .systemFont(ofSize: 13, weight: .medium)

        let runningAdd = makeButton(title: "Ignore Selected", action: #selector(ignoreSelectedRunningApp))
        let installedAdd = makeButton(title: "Ignore Selected", action: #selector(ignoreSelectedInstalledApp))
        let manualAdd = makeButton(title: "Add", action: #selector(addManualRule))

        manualField.placeholderString = "com.apple.finder"
        manualField.target = self
        manualField.action = #selector(addManualRule)

        ignoreRulesStack.orientation = .vertical
        ignoreRulesStack.spacing = 8
        ignoreRulesStack.alignment = .leading

        let runningRow = NSStackView(views: [runningAppsPopup, runningAdd])
        runningRow.orientation = .horizontal
        runningRow.spacing = 10
        runningRow.alignment = .centerY

        let installedRow = NSStackView(views: [installedAppsPopup, installedAdd])
        installedRow.orientation = .horizontal
        installedRow.spacing = 10
        installedRow.alignment = .centerY

        let manualRow = NSStackView(views: [manualField, manualAdd])
        manualRow.orientation = .horizontal
        manualRow.spacing = 10
        manualRow.alignment = .centerY

        let closeButton = makeButton(title: "Done", action: #selector(closeSheet))

        let stack = NSStackView(views: [
            titleLabel,
            runningLabel,
            runningRow,
            installedLabel,
            installedRow,
            manualLabel,
            manualRow,
            NSTextField(labelWithString: "Current rules"),
            ignoreRulesStack,
            closeButton
        ])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -20),
            runningAppsPopup.widthAnchor.constraint(greaterThanOrEqualToConstant: 320),
            installedAppsPopup.widthAnchor.constraint(greaterThanOrEqualToConstant: 320),
            manualField.widthAnchor.constraint(greaterThanOrEqualToConstant: 320)
        ])
    }

    private func reloadCatalogs() {
        runningApps = coordinator.runningApplications()
        installedApps = coordinator.installedApplications()

        populate(popup: runningAppsPopup, with: runningApps)
        populate(popup: installedAppsPopup, with: installedApps)
    }

    private func populate(popup: NSPopUpButton, with entries: [AppCatalogEntry]) {
        popup.removeAllItems()
        if entries.isEmpty {
            popup.addItem(withTitle: "No apps available")
            popup.isEnabled = false
            return
        }

        popup.isEnabled = true
        for entry in entries {
            popup.addItem(withTitle: "\(entry.name) (\(entry.bundleID))")
        }
    }

    private func makeButton(title: String, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        return button
    }

    private func rebuildIgnoreRules() {
        for view in ignoreRulesStack.arrangedSubviews {
            ignoreRulesStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        if ignoreRules.isEmpty {
            let label = NSTextField(labelWithString: "No ignored apps configured.")
            label.textColor = .secondaryLabelColor
            ignoreRulesStack.addArrangedSubview(label)
            return
        }

        for rule in ignoreRules {
            let label = NSTextField(labelWithString: "\(rule.type.rawValue): \(rule.pattern)")
            label.lineBreakMode = .byTruncatingMiddle

            let removeButton = makeButton(title: "Remove", action: #selector(removeRule(_:)))
            removeButton.identifier = NSUserInterfaceItemIdentifier(rule.pattern)
            removeButton.tag = rule.type == .bundleIdRegex ? 1 : 0

            let row = NSStackView(views: [label, NSView(), removeButton])
            row.orientation = .horizontal
            row.spacing = 8
            row.alignment = .centerY
            ignoreRulesStack.addArrangedSubview(row)
        }
    }

    @objc private func ignoreSelectedRunningApp() {
        guard runningApps.indices.contains(runningAppsPopup.indexOfSelectedItem) else { return }
        coordinator.addIgnoredApp(runningApps[runningAppsPopup.indexOfSelectedItem])
        ignoreRules = coordinator.settingsState().ignoreRules
        rebuildIgnoreRules()
    }

    @objc private func ignoreSelectedInstalledApp() {
        guard installedApps.indices.contains(installedAppsPopup.indexOfSelectedItem) else { return }
        coordinator.addIgnoredApp(installedApps[installedAppsPopup.indexOfSelectedItem])
        ignoreRules = coordinator.settingsState().ignoreRules
        rebuildIgnoreRules()
    }

    @objc private func addManualRule() {
        let bundleID = manualField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !bundleID.isEmpty else { return }
        coordinator.addIgnoredBundleID(bundleID)
        manualField.stringValue = ""
        ignoreRules = coordinator.settingsState().ignoreRules
        rebuildIgnoreRules()
    }

    @objc private func removeRule(_ sender: NSButton) {
        guard let pattern = sender.identifier?.rawValue else { return }
        let type: IgnoreRule.RuleType = sender.tag == 1 ? .bundleIdRegex : .bundleId
        coordinator.removeIgnoreRule(IgnoreRule(type: type, pattern: pattern))
        ignoreRules = coordinator.settingsState().ignoreRules
        rebuildIgnoreRules()
    }

    @objc private func closeSheet() {
        guard let window else { return }
        if let parent = window.sheetParent {
            parent.endSheet(window)
        } else {
            close()
        }
    }
}
