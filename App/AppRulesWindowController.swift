import AppKit
import UniformTypeIdentifiers
import YabaiDimmerCore

@MainActor
final class AppRulesWindowController: NSWindowController {
    private let coordinator: DimmerCoordinator

    private let rulesStack = NSStackView()
    private let manualField = NSTextField(string: "")
    private let addApplicationButton = NSButton(title: "Add Application...", target: nil, action: nil)
    private let addManualButton = NSButton(title: "Add Bundle ID", target: nil, action: nil)

    private var ignoreRules: [IgnoreRule] = []

    init(coordinator: DimmerCoordinator) {
        self.coordinator = coordinator

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 520),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "App Exceptions"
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
        rebuildRules()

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

        let titleLabel = NSTextField(labelWithString: "App Exceptions")
        titleLabel.font = .systemFont(ofSize: 22, weight: .semibold)

        let subtitleLabel = NSTextField(labelWithString: "Choose apps that should never trigger dimming. Defaults are regular rules and can be removed.")
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.maximumNumberOfLines = 0
        subtitleLabel.lineBreakMode = .byWordWrapping

        addApplicationButton.bezelStyle = .rounded
        addApplicationButton.controlSize = .large
        addApplicationButton.target = self
        addApplicationButton.action = #selector(addApplication)

        manualField.placeholderString = "com.example.Application"
        manualField.target = self
        manualField.action = #selector(addManualRule)

        addManualButton.bezelStyle = .rounded
        addManualButton.target = self
        addManualButton.action = #selector(addManualRule)

        let manualRow = NSStackView(views: [manualField, addManualButton])
        manualRow.orientation = .horizontal
        manualRow.spacing = 10
        manualRow.alignment = .centerY

        let addGroup = groupedBox(views: [
            row(title: "Application", detail: "Pick an app bundle; YabaiDimmer reads its bundle ID.", control: addApplicationButton),
            separator(),
            row(title: "Manual Bundle ID", detail: "Use this only when an app is not in Applications.", control: manualRow)
        ])

        let rulesTitle = NSTextField(labelWithString: "Current Exceptions")
        rulesTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        rulesTitle.textColor = .secondaryLabelColor

        rulesStack.orientation = .vertical
        rulesStack.spacing = 0
        rulesStack.alignment = .leading

        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        let rulesContainer = NSView()
        rulesContainer.translatesAutoresizingMaskIntoConstraints = false
        rulesStack.translatesAutoresizingMaskIntoConstraints = false
        rulesContainer.addSubview(rulesStack)
        scrollView.documentView = rulesContainer

        let closeButton = NSButton(title: "Done", target: self, action: #selector(closeSheet))
        closeButton.bezelStyle = .rounded

        let stack = NSStackView(views: [
            titleLabel,
            subtitleLabel,
            addGroup,
            rulesTitle,
            scrollView,
            closeButton
        ])
        stack.orientation = .vertical
        stack.spacing = 14
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -20),
            subtitleLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
            addGroup.widthAnchor.constraint(equalTo: stack.widthAnchor),
            manualField.widthAnchor.constraint(greaterThanOrEqualToConstant: 260),
            scrollView.widthAnchor.constraint(equalTo: stack.widthAnchor),
            scrollView.heightAnchor.constraint(greaterThanOrEqualToConstant: 180),
            rulesStack.leadingAnchor.constraint(equalTo: rulesContainer.leadingAnchor),
            rulesStack.trailingAnchor.constraint(equalTo: rulesContainer.trailingAnchor),
            rulesStack.topAnchor.constraint(equalTo: rulesContainer.topAnchor),
            rulesStack.bottomAnchor.constraint(equalTo: rulesContainer.bottomAnchor),
            rulesStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor)
        ])
    }

    private func groupedBox(views: [NSView]) -> NSBox {
        let box = NSBox()
        box.boxType = .custom
        box.cornerRadius = 12
        box.borderWidth = 1
        box.borderColor = .separatorColor
        box.fillColor = NSColor.controlBackgroundColor.withAlphaComponent(0.62)
        box.contentViewMargins = NSSize(width: 0, height: 0)

        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.spacing = 0
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.contentView = stack
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            stack.topAnchor.constraint(equalTo: box.topAnchor),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor)
        ])
        return box
    }

    private func row(title: String, detail: String, control: NSView) -> NSView {
        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: 14, weight: .medium)
        let detailLabel = NSTextField(labelWithString: detail)
        detailLabel.textColor = .secondaryLabelColor
        detailLabel.font = .systemFont(ofSize: 12)
        detailLabel.maximumNumberOfLines = 0

        let labels = NSStackView(views: [titleLabel, detailLabel])
        labels.orientation = .vertical
        labels.spacing = 3
        labels.alignment = .leading

        let spacer = NSView()
        let row = NSStackView(views: [labels, spacer, control])
        row.orientation = .horizontal
        row.spacing = 16
        row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 18),
            row.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -18),
            row.topAnchor.constraint(equalTo: container.topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -12),
            container.heightAnchor.constraint(greaterThanOrEqualToConstant: 62)
        ])
        return container
    }

    private func separator() -> NSBox {
        let box = NSBox()
        box.boxType = .separator
        return box
    }

    private func rebuildRules() {
        for view in rulesStack.arrangedSubviews {
            rulesStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        if ignoreRules.isEmpty {
            let empty = NSTextField(labelWithString: "No app exceptions configured.")
            empty.textColor = .secondaryLabelColor
            empty.alignment = .center
            empty.translatesAutoresizingMaskIntoConstraints = false
            let wrapper = NSView()
            wrapper.addSubview(empty)
            NSLayoutConstraint.activate([
                empty.centerXAnchor.constraint(equalTo: wrapper.centerXAnchor),
                empty.centerYAnchor.constraint(equalTo: wrapper.centerYAnchor),
                wrapper.heightAnchor.constraint(equalToConstant: 96)
            ])
            rulesStack.addArrangedSubview(wrapper)
            return
        }

        let catalog = appCatalogByBundleID()
        for (index, rule) in ignoreRules.enumerated() {
            rulesStack.addArrangedSubview(ruleRow(for: rule, catalog: catalog))
            if index < ignoreRules.count - 1 {
                rulesStack.addArrangedSubview(separator())
            }
        }
    }

    private func ruleRow(for rule: IgnoreRule, catalog: [String: AppCatalogEntry]) -> NSView {
        let app = catalog[rule.pattern]
        let iconView = NSImageView()
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.image = app.flatMap { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSImage(named: NSImage.applicationIconName)
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let title = NSTextField(labelWithString: app?.name ?? rule.pattern)
        title.font = .systemFont(ofSize: 14, weight: .medium)
        let detail = NSTextField(labelWithString: rule.type == .bundleId ? rule.pattern : "Regex: \(rule.pattern)")
        detail.textColor = .secondaryLabelColor
        detail.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        detail.lineBreakMode = .byTruncatingMiddle

        let labels = NSStackView(views: [title, detail])
        labels.orientation = .vertical
        labels.spacing = 3
        labels.alignment = .leading

        let removeButton = NSButton(title: "Remove", target: self, action: #selector(removeRule(_:)))
        removeButton.bezelStyle = .rounded
        removeButton.controlSize = .small
        removeButton.identifier = NSUserInterfaceItemIdentifier(rule.pattern)
        removeButton.tag = rule.type == .bundleIdRegex ? 1 : 0

        let row = NSStackView(views: [iconView, labels, NSView(), removeButton])
        row.orientation = .horizontal
        row.spacing = 12
        row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(row)
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 32),
            iconView.heightAnchor.constraint(equalToConstant: 32),
            row.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            row.topAnchor.constraint(equalTo: container.topAnchor, constant: 9),
            row.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -9),
            container.heightAnchor.constraint(greaterThanOrEqualToConstant: 54)
        ])
        return container
    }

    private func appCatalogByBundleID() -> [String: AppCatalogEntry] {
        let apps = coordinator.installedApplications() + coordinator.runningApplications()
        return Dictionary(apps.map { ($0.bundleID, $0) }, uniquingKeysWith: { first, second in
            first.path.isEmpty ? second : first
        })
    }

    @objc private func addApplication() {
        let panel = NSOpenPanel()
        panel.title = "Choose Application"
        panel.message = "Choose an app to exclude from dimming."
        panel.prompt = "Add Exception"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)

        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let bundle = Bundle(url: url), let bundleID = bundle.bundleIdentifier else {
            showInvalidApplicationAlert()
            return
        }

        coordinator.addIgnoredBundleID(bundleID)
        ignoreRules = coordinator.settingsState().ignoreRules
        rebuildRules()
    }

    @objc private func addManualRule() {
        let bundleID = manualField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !bundleID.isEmpty else { return }
        coordinator.addIgnoredBundleID(bundleID)
        manualField.stringValue = ""
        ignoreRules = coordinator.settingsState().ignoreRules
        rebuildRules()
    }

    @objc private func removeRule(_ sender: NSButton) {
        guard let pattern = sender.identifier?.rawValue else { return }
        let type: IgnoreRule.RuleType = sender.tag == 1 ? .bundleIdRegex : .bundleId
        coordinator.removeIgnoreRule(IgnoreRule(type: type, pattern: pattern))
        ignoreRules = coordinator.settingsState().ignoreRules
        rebuildRules()
    }

    @objc private func closeSheet() {
        guard let window else { return }
        if let parent = window.sheetParent {
            parent.endSheet(window)
        } else {
            close()
        }
    }

    private func showInvalidApplicationAlert() {
        let alert = NSAlert()
        alert.messageText = "Unable to read application bundle ID"
        alert.informativeText = "Choose a valid .app bundle."
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
