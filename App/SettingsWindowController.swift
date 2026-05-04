import AppKit
import Carbon.HIToolbox
import YabaiDimmerCore

@MainActor
final class SettingsWindowController: NSWindowController {
    private enum Tab: Int, CaseIterable {
        case general
        case advanced
        case displays
        case apps
        case shortcuts

        var title: String {
            switch self {
            case .general: return "General"
            case .advanced: return "Advanced"
            case .displays: return "Displays"
            case .apps: return "App Exceptions"
            case .shortcuts: return "Shortcuts"
            }
        }

        var symbolName: String {
            switch self {
            case .general: return "gearshape.fill"
            case .advanced: return "slider.horizontal.3"
            case .displays: return "display"
            case .apps: return "app.badge"
            case .shortcuts: return "keyboard"
            }
        }
    }

    private let coordinator: DimmerCoordinator
    private let diagnosticsController: DiagnosticsWindowController
    private let rulesWindowController: AppRulesWindowController
    private let shortcutRecorderWindowController = ShortcutRecorderWindowController()

    private let stateLabel = NSTextField(labelWithString: "State: Initializing...")
    private let accessibilityLabel = NSTextField(labelWithString: "Accessibility: Checking...")
    private let grantAccessButton = NSButton(title: "Grant Accessibility", target: nil, action: nil)
    private let tabControl = NSSegmentedControl(labels: Tab.allCases.map(\.title), trackingMode: .selectOne, target: nil, action: nil)
    private let tabContainer = NSView()
    private let pageTitleLabel = NSTextField(labelWithString: "General")
    private var sidebarButtons: [Tab: NSButton] = [:]
    private var selectedTab: Tab = .general

    private let enableCheckbox = NSButton(checkboxWithTitle: "Enable dimming", target: nil, action: nil)
    private let dimSlider = NSSlider(value: 0.2, minValue: 0.1, maxValue: 1.0, target: nil, action: nil)
    private let dimValueButton = NSButton(title: "20%", target: nil, action: nil)
    private let showMenuBarCheckbox = NSButton(checkboxWithTitle: "Show in menu bar", target: nil, action: nil)
    private let launchAtLoginCheckbox = NSButton(checkboxWithTitle: "Launch at login", target: nil, action: nil)

    private let focusModeOneWindowButton = NSButton(radioButtonWithTitle: "Highlight: One window only", target: nil, action: nil)
    private let focusModeAllWindowsButton = NSButton(radioButtonWithTitle: "Highlight: All front windows of active app", target: nil, action: nil)
    private let colorWell = NSColorWell(frame: NSRect(x: 0, y: 0, width: 56, height: 28))
    private let colorHexField = NSTextField(string: "")
    private let colorRGBLabel = NSTextField(labelWithString: "RGB: 0, 0, 0")
    private let delaySlider = NSSlider(value: 0, minValue: 0, maxValue: 3, target: nil, action: nil)
    private let delayValueButton = NSButton(title: "Off", target: nil, action: nil)
    private let rulesButton = NSButton(title: "Rules for Apps", target: nil, action: nil)
    private let ignoreFocusedButton = NSButton(title: "Ignore focused app", target: nil, action: nil)

    private let displayDimOtherDisplaysButton = NSButton(radioButtonWithTitle: "Dim all windows on displays without keyboard focus", target: nil, action: nil)
    private let displayHighlightOtherDisplaysButton = NSButton(radioButtonWithTitle: "Highlight windows even on displays without keyboard focus", target: nil, action: nil)

    private let shortcutsEnabledCheckbox = NSButton(checkboxWithTitle: "Enable global shortcuts", target: nil, action: nil)
    private let shortcutToggleButton = NSButton(title: "Not set", target: nil, action: nil)
    private let shortcutIncreaseButton = NSButton(title: "Not set", target: nil, action: nil)
    private let shortcutDecreaseButton = NSButton(title: "Not set", target: nil, action: nil)
    private let clearToggleShortcutButton = NSButton(title: "Clear", target: nil, action: nil)
    private let clearIncreaseShortcutButton = NSButton(title: "Clear", target: nil, action: nil)
    private let clearDecreaseShortcutButton = NSButton(title: "Clear", target: nil, action: nil)

    private var tabViews: [Tab: NSView] = [:]
    private var currentState: DimmerCoordinator.SettingsState?

    init(coordinator: DimmerCoordinator, diagnosticsController: DiagnosticsWindowController) {
        self.coordinator = coordinator
        self.diagnosticsController = diagnosticsController
        self.rulesWindowController = AppRulesWindowController(coordinator: coordinator)

        let window = SettingsWindow(
            contentRect: NSRect(x: 0, y: 0, width: 880, height: 620),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "YabaiDimmer"
        window.center()
        window.isReleasedWhenClosed = false

        super.init(window: window)

        buildInterface()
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

    func presentAccessibilityGuide() {
        showSettingsWindow()
        let alert = NSAlert()
        alert.messageText = "Allow YabaiDimmer in Accessibility"
        alert.informativeText = "If macOS keeps showing Accessibility as disabled, remove the stale YabaiDimmer entry from the Accessibility list, drag the app below into the list, then turn it on."
        alert.accessoryView = PermissionDragGuideView(appURL: Bundle.main.bundleURL)
        alert.addButton(withTitle: "Done")
        alert.addButton(withTitle: "Open Accessibility Settings")

        let response = alert.runModal()
        if response == .alertSecondButtonReturn {
            openAccessibilitySettings()
        }
    }

    func update(state: DimmerCoordinator.SettingsState) {
        currentState = state
        stateLabel.stringValue = "State: \(state.stateDescription)"
        accessibilityLabel.stringValue = state.accessibilityGranted
            ? "Accessibility: Granted"
            : "Accessibility: Required for dimming"
        grantAccessButton.isHidden = state.accessibilityGranted

        enableCheckbox.state = state.enabled ? .on : .off
        showMenuBarCheckbox.state = state.showMenuBarIcon ? .on : .off
        launchAtLoginCheckbox.state = state.launchAtLogin ? .on : .off
        shortcutsEnabledCheckbox.state = state.shortcutsEnabled ? .on : .off
        shortcutToggleButton.isEnabled = state.shortcutsEnabled
        shortcutIncreaseButton.isEnabled = state.shortcutsEnabled
        shortcutDecreaseButton.isEnabled = state.shortcutsEnabled
        clearToggleShortcutButton.isEnabled = state.shortcutsEnabled && state.shortcuts.toggle != nil
        clearIncreaseShortcutButton.isEnabled = state.shortcutsEnabled && state.shortcuts.increaseIntensity != nil
        clearDecreaseShortcutButton.isEnabled = state.shortcutsEnabled && state.shortcuts.decreaseIntensity != nil

        dimSlider.doubleValue = state.opacity
        dimValueButton.title = percentTitle(for: state.opacity)

        colorHexField.stringValue = state.dimColorHex
        if let color = NSColor(hex: state.dimColorHex) {
            colorWell.color = color
            colorRGBLabel.stringValue = rgbTitle(for: color)
        }

        delaySlider.doubleValue = Double(state.animationDelayMs) / 1000.0
        delayValueButton.title = delayTitle(milliseconds: state.animationDelayMs)

        focusModeOneWindowButton.state = state.focusMode == .frontWindowOnly ? .on : .off
        focusModeAllWindowsButton.state = state.focusMode == .allFrontWindowsOfActiveApp ? .on : .off
        displayDimOtherDisplaysButton.state = state.displayBehavior == .dimOtherDisplays ? .on : .off
        displayHighlightOtherDisplaysButton.state = state.displayBehavior == .highlightOtherDisplays ? .on : .off

        ignoreFocusedButton.isEnabled = state.focusedBundleID != nil
        if let appName = state.focusedAppName, let bundleID = state.focusedBundleID {
            ignoreFocusedButton.title = "Ignore focused app: \(appName) (\(bundleID))"
        } else {
            ignoreFocusedButton.title = "Ignore focused app"
        }

        shortcutToggleButton.title = shortcutDescription(state.shortcuts.toggle)
        shortcutIncreaseButton.title = shortcutDescription(state.shortcuts.increaseIntensity)
        shortcutDecreaseButton.title = shortcutDescription(state.shortcuts.decreaseIntensity)
    }

    private func buildInterface() {
        guard let window else { return }
        let contentView = NSView(frame: window.contentRect(forFrameRect: window.frame))
        window.contentView = contentView

        let appTitleLabel = NSTextField(labelWithString: "YabaiDimmer")
        appTitleLabel.font = .systemFont(ofSize: 20, weight: .semibold)
        appTitleLabel.textColor = .labelColor
        stateLabel.font = .systemFont(ofSize: 13, weight: .medium)
        accessibilityLabel.textColor = .secondaryLabelColor

        grantAccessButton.bezelStyle = .rounded
        grantAccessButton.target = self
        grantAccessButton.action = #selector(requestAccessibility)

        tabContainer.translatesAutoresizingMaskIntoConstraints = false
        pageTitleLabel.font = .systemFont(ofSize: 24, weight: .semibold)

        let diagnosticsButton = makeButton(title: "Show Diagnostics", action: #selector(showDiagnostics))
        let reloadButton = makeButton(title: "Reload Config", action: #selector(reloadConfig))
        let openConfigButton = makeButton(title: "Open Config Folder", action: #selector(openConfigFolder))
        let openLogsButton = makeButton(title: "Open Logs Folder", action: #selector(openLogsFolder))

        let footer = NSStackView(views: [reloadButton, openConfigButton, openLogsButton, diagnosticsButton])
        footer.orientation = .horizontal
        footer.spacing = 10
        footer.alignment = .centerY

        let sidebarButtons = Tab.allCases.map(makeSidebarButton(for:))
        let sidebarStack = NSStackView(views: [
            appTitleLabel,
            separator()
        ] + sidebarButtons)
        sidebarStack.orientation = .vertical
        sidebarStack.spacing = 8
        sidebarStack.alignment = .leading
        sidebarStack.translatesAutoresizingMaskIntoConstraints = false

        let sidebar = NSVisualEffectView()
        sidebar.material = .sidebar
        sidebar.blendingMode = .behindWindow
        sidebar.state = .active
        sidebar.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(sidebarStack)

        let contentStack = NSStackView(views: [
            pageTitleLabel,
            stateLabel,
            accessibilityLabel,
            grantAccessButton,
            tabContainer,
            footer
        ])
        contentStack.orientation = .vertical
        contentStack.spacing = 14
        contentStack.alignment = .leading
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        let contentPanel = NSView()
        contentPanel.translatesAutoresizingMaskIntoConstraints = false
        contentPanel.addSubview(contentStack)

        let split = NSSplitView()
        split.isVertical = true
        split.dividerStyle = .thin
        split.translatesAutoresizingMaskIntoConstraints = false
        split.addArrangedSubview(sidebar)
        split.addArrangedSubview(contentPanel)

        contentView.addSubview(split)
        NSLayoutConstraint.activate([
            split.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            split.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            split.topAnchor.constraint(equalTo: contentView.topAnchor),
            split.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            sidebar.widthAnchor.constraint(equalToConstant: 230),
            sidebarStack.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 18),
            sidebarStack.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor, constant: -18),
            sidebarStack.topAnchor.constraint(equalTo: sidebar.topAnchor, constant: 26),

            contentStack.leadingAnchor.constraint(equalTo: contentPanel.leadingAnchor, constant: 28),
            contentStack.trailingAnchor.constraint(equalTo: contentPanel.trailingAnchor, constant: -28),
            contentStack.topAnchor.constraint(equalTo: contentPanel.topAnchor, constant: 26),
            contentStack.bottomAnchor.constraint(lessThanOrEqualTo: contentPanel.bottomAnchor, constant: -24),
            tabContainer.widthAnchor.constraint(equalTo: contentStack.widthAnchor),
            tabContainer.heightAnchor.constraint(greaterThanOrEqualToConstant: 360),
            grantAccessButton.leadingAnchor.constraint(equalTo: contentStack.leadingAnchor)
        ])

        buildGeneralTab()
        buildAdvancedTab()
        buildDisplaysTab()
        buildAppsTab()
        buildShortcutsTab()
        showTab(.general)
    }

    private func buildGeneralTab() {
        let dimLabel = NSTextField(labelWithString: "Dim amount")
        dimLabel.font = .systemFont(ofSize: 13, weight: .medium)

        enableCheckbox.target = self
        enableCheckbox.action = #selector(toggleEnabled)

        dimSlider.isContinuous = true
        dimSlider.target = self
        dimSlider.action = #selector(dimSliderChanged)

        dimValueButton.isBordered = false
        dimValueButton.font = .systemFont(ofSize: 15, weight: .semibold)
        dimValueButton.contentTintColor = .labelColor
        dimValueButton.target = self
        dimValueButton.action = #selector(editDimValue)

        showMenuBarCheckbox.target = self
        showMenuBarCheckbox.action = #selector(toggleMenuBarIcon)

        launchAtLoginCheckbox.target = self
        launchAtLoginCheckbox.action = #selector(toggleLaunchAtLogin)

        let dimRow = NSStackView(views: [dimLabel, NSView(), dimValueButton])
        dimRow.orientation = .horizontal
        dimRow.alignment = .centerY

        let stack = NSStackView(views: [
            enableCheckbox,
            dimRow,
            dimSlider,
            showMenuBarCheckbox,
            launchAtLoginCheckbox
        ])
        stack.orientation = .vertical
        stack.spacing = 14
        stack.alignment = .leading

        addTabView(stack, for: .general)
    }

    private func buildAdvancedTab() {
        configureRadioButton(focusModeOneWindowButton, action: #selector(changeFocusMode))
        configureRadioButton(focusModeAllWindowsButton, action: #selector(changeFocusMode))

        colorHexField.placeholderString = "#000000"
        colorHexField.target = self
        colorHexField.action = #selector(commitColorHex)

        colorWell.target = self
        colorWell.action = #selector(colorWellChanged)

        delaySlider.numberOfTickMarks = 4
        delaySlider.allowsTickMarkValuesOnly = false
        delaySlider.target = self
        delaySlider.action = #selector(delaySliderChanged)

        delayValueButton.isBordered = false
        delayValueButton.font = .systemFont(ofSize: 15, weight: .semibold)
        delayValueButton.contentTintColor = .labelColor
        delayValueButton.target = self
        delayValueButton.action = #selector(editDelayValue)

        let colorRow = NSStackView(views: [colorWell, colorHexField, colorRGBLabel])
        colorRow.orientation = .horizontal
        colorRow.spacing = 10
        colorRow.alignment = .centerY

        let delayRow = NSStackView(views: [NSTextField(labelWithString: "Delay of dimming"), NSView(), delayValueButton])
        delayRow.orientation = .horizontal
        delayRow.alignment = .centerY

        let stack = NSStackView(views: [
            NSTextField(labelWithString: "Highlight mode"),
            focusModeOneWindowButton,
            focusModeAllWindowsButton,
            separator(),
            NSTextField(labelWithString: "Dim color"),
            colorRow,
            NSTextField(labelWithString: "Animation: Ease Out"),
            delayRow,
            delaySlider
        ])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.alignment = .leading

        addTabView(stack, for: .advanced)
    }

    private func buildDisplaysTab() {
        configureRadioButton(displayDimOtherDisplaysButton, action: #selector(changeDisplayBehavior))
        configureRadioButton(displayHighlightOtherDisplaysButton, action: #selector(changeDisplayBehavior))

        let stack = NSStackView(views: [displayDimOtherDisplaysButton, displayHighlightOtherDisplaysButton])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.alignment = .leading

        addTabView(stack, for: .displays)
    }

    private func buildAppsTab() {
        rulesButton.title = "Manage App Exceptions..."
        rulesButton.bezelStyle = .rounded
        rulesButton.controlSize = .large
        rulesButton.target = self
        rulesButton.action = #selector(openRules)

        ignoreFocusedButton.bezelStyle = .rounded
        ignoreFocusedButton.target = self
        ignoreFocusedButton.action = #selector(ignoreFocusedApp)

        let appGroup = groupedSection(views: [
            settingsRow(
                title: "Choose application",
                detail: "Pick a .app bundle from Applications; YabaiDimmer reads its bundle ID.",
                control: rulesButton
            ),
            separator(),
            settingsRow(
                title: "Current focused app",
                detail: "Quickly add the active app when its main window is focused.",
                control: ignoreFocusedButton
            )
        ])

        let stack = NSStackView(views: [appGroup])
        stack.orientation = .vertical
        stack.spacing = 16
        stack.alignment = .leading

        addTabView(stack, for: .apps)
    }

    private func buildShortcutsTab() {
        shortcutsEnabledCheckbox.target = self
        shortcutsEnabledCheckbox.action = #selector(toggleShortcutsEnabled)

        configureShortcutButton(shortcutToggleButton, action: #selector(recordToggleShortcut))
        configureShortcutButton(shortcutIncreaseButton, action: #selector(recordIncreaseShortcut))
        configureShortcutButton(shortcutDecreaseButton, action: #selector(recordDecreaseShortcut))

        configureClearShortcutButton(clearToggleShortcutButton, action: #selector(clearToggleShortcut))
        configureClearShortcutButton(clearIncreaseShortcutButton, action: #selector(clearIncreaseShortcut))
        configureClearShortcutButton(clearDecreaseShortcutButton, action: #selector(clearDecreaseShortcut))

        let hintLabel = NSTextField(labelWithString: "These shortcuts are global and adjust dimming even when YabaiDimmer is not frontmost.")
        hintLabel.textColor = .secondaryLabelColor
        hintLabel.maximumNumberOfLines = 0
        hintLabel.lineBreakMode = .byWordWrapping

        let toggleRow = shortcutRow(
            title: "Toggle on/off",
            button: shortcutToggleButton,
            clearButton: clearToggleShortcutButton
        )
        let increaseRow = shortcutRow(
            title: "Intensity +20%",
            button: shortcutIncreaseButton,
            clearButton: clearIncreaseShortcutButton
        )
        let decreaseRow = shortcutRow(
            title: "Intensity -20%",
            button: shortcutDecreaseButton,
            clearButton: clearDecreaseShortcutButton
        )

        let stack = NSStackView(views: [
            shortcutsEnabledCheckbox,
            toggleRow,
            increaseRow,
            decreaseRow,
            hintLabel
        ])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.alignment = .leading

        addTabView(stack, for: .shortcuts)
    }

    private func addTabView(_ stack: NSStackView, for tab: Tab) {
        stack.translatesAutoresizingMaskIntoConstraints = false
        tabViews[tab] = stack
    }

    private func showTab(_ tab: Tab) {
        selectedTab = tab
        pageTitleLabel.stringValue = tab.title
        for (buttonTab, button) in sidebarButtons {
            button.state = buttonTab == tab ? .on : .off
        }
        tabContainer.subviews.forEach { $0.removeFromSuperview() }
        guard let tabView = tabViews[tab] else { return }
        tabContainer.addSubview(tabView)
        NSLayoutConstraint.activate([
            tabView.leadingAnchor.constraint(equalTo: tabContainer.leadingAnchor),
            tabView.trailingAnchor.constraint(equalTo: tabContainer.trailingAnchor),
            tabView.topAnchor.constraint(equalTo: tabContainer.topAnchor),
            tabView.bottomAnchor.constraint(lessThanOrEqualTo: tabContainer.bottomAnchor)
        ])
    }

    private func makeSidebarButton(for tab: Tab) -> NSButton {
        let button = NSButton(title: tab.title, target: self, action: #selector(selectSidebarTab(_:)))
        button.bezelStyle = .rounded
        button.setButtonType(.pushOnPushOff)
        button.image = NSImage(systemSymbolName: tab.symbolName, accessibilityDescription: tab.title)
        button.imagePosition = .imageLeading
        button.alignment = .left
        button.tag = tab.rawValue
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: 190).isActive = true
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 36).isActive = true
        sidebarButtons[tab] = button
        return button
    }

    private func configureRadioButton(_ button: NSButton, action: Selector) {
        button.setButtonType(.radio)
        button.target = self
        button.action = action
    }

    private func configureShortcutButton(_ button: NSButton, action: Selector) {
        button.bezelStyle = .rounded
        button.target = self
        button.action = action
    }

    private func configureClearShortcutButton(_ button: NSButton, action: Selector) {
        button.bezelStyle = .rounded
        button.target = self
        button.action = action
    }

    private func makeButton(title: String, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        return button
    }

    private func groupedSection(views: [NSView]) -> NSBox {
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

    private func settingsRow(title: String, detail: String, control: NSView) -> NSView {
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

        let row = NSStackView(views: [labels, NSView(), control])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 16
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

    private func percentTitle(for opacity: Double) -> String {
        "\(Int((opacity * 100).rounded()))%"
    }

    private func delayTitle(milliseconds: Int) -> String {
        if milliseconds == 0 {
            return "Off"
        }
        return String(format: "%.1fs", Double(milliseconds) / 1000.0)
    }

    private func rgbTitle(for color: NSColor) -> String {
        let rgbColor = color.usingColorSpace(.deviceRGB) ?? color
        return "RGB: \(Int((rgbColor.redComponent * 255).rounded())), \(Int((rgbColor.greenComponent * 255).rounded())), \(Int((rgbColor.blueComponent * 255).rounded()))"
    }

    private func shortcutRow(title: String, button: NSButton, clearButton: NSButton) -> NSStackView {
        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: 13, weight: .medium)

        let row = NSStackView(views: [titleLabel, NSView(), button, clearButton])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 10
        return row
    }

    private func shortcutDescription(_ shortcut: ShortcutDescriptor?) -> String {
        guard let shortcut else { return "Not set" }
        let modifiers = modifierSymbols(shortcut.carbonModifiers)
        return modifiers + keyString(for: shortcut.keyCode)
    }

    private func modifierSymbols(_ carbonModifiers: UInt32) -> String {
        var result = ""
        if carbonModifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if carbonModifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if carbonModifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if carbonModifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        return result
    }

    private func keyString(for keyCode: UInt32) -> String {
        if let translated = translatedKeyString(for: keyCode) {
            return translated
        }
        switch Int(keyCode) {
        case kVK_Return: return "Return"
        case kVK_Tab: return "Tab"
        case kVK_Space: return "Space"
        case kVK_Delete: return "Delete"
        case kVK_Escape: return "Escape"
        case kVK_LeftArrow: return "Left Arrow"
        case kVK_RightArrow: return "Right Arrow"
        case kVK_UpArrow: return "Up Arrow"
        case kVK_DownArrow: return "Down Arrow"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_Minus: return "-"
        default: return String(keyCode)
        }
    }

    @objc private func changeTab() {
        let tab = Tab(rawValue: tabControl.selectedSegment) ?? .general
        showTab(tab)
    }

    @objc private func selectSidebarTab(_ sender: NSButton) {
        let tab = Tab(rawValue: sender.tag) ?? .general
        showTab(tab)
    }

    @objc private func toggleEnabled() {
        coordinator.setEnabled(enableCheckbox.state == .on)
    }

    @objc private func dimSliderChanged() {
        let rawValue = dimSlider.doubleValue
        let hasCommand = NSApp.currentEvent?.modifierFlags.contains(.command) ?? false
        let adjusted = hasCommand ? rawValue : (round(rawValue * 10.0) / 10.0)
        dimSlider.doubleValue = adjusted
        coordinator.setDimOpacity(adjusted)
    }

    @objc private func editDimValue() {
        let alert = NSAlert()
        alert.messageText = "Set exact dim amount"
        alert.informativeText = "Enter a value from 0 to 100."
        let field = NSTextField(string: "\(Int(((currentState?.opacity ?? 0.2) * 100).rounded()))")
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let percent = min(max(Int(field.stringValue) ?? 20, 0), 100)
        coordinator.setDimOpacity(Double(percent) / 100.0)
    }

    @objc private func toggleMenuBarIcon() {
        coordinator.setShowMenuBarIcon(showMenuBarCheckbox.state == .on)
    }

    @objc private func toggleLaunchAtLogin() {
        coordinator.setLaunchAtLogin(launchAtLoginCheckbox.state == .on)
    }

    @objc private func changeFocusMode() {
        let mode: AppConfig.FocusMode = focusModeOneWindowButton.state == .on ? .frontWindowOnly : .allFrontWindowsOfActiveApp
        coordinator.setFocusMode(mode)
    }

    @objc private func colorWellChanged() {
        let color = colorWell.color.usingColorSpace(.deviceRGB) ?? colorWell.color
        colorHexField.stringValue = color.hexString
        colorRGBLabel.stringValue = rgbTitle(for: color)
        coordinator.setDimColorHex(color.hexString)
    }

    @objc private func commitColorHex() {
        let hex = colorHexField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        coordinator.setDimColorHex(hex)
        if let color = NSColor(hex: hex) {
            colorWell.color = color
            colorRGBLabel.stringValue = rgbTitle(for: color)
        }
    }

    @objc private func delaySliderChanged() {
        let milliseconds = Int((delaySlider.doubleValue * 10.0).rounded() / 10.0 * 1000.0)
        coordinator.setAnimationDelayMs(milliseconds)
    }

    @objc private func editDelayValue() {
        let alert = NSAlert()
        alert.messageText = "Set exact dim delay"
        alert.informativeText = "Enter a value in seconds from 0.0 to 3.0."
        let field = NSTextField(string: String(format: "%.1f", Double(currentState?.animationDelayMs ?? 0) / 1000.0))
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let seconds = min(max(Double(field.stringValue) ?? 0.0, 0.0), 3.0)
        coordinator.setAnimationDelayMs(Int((seconds * 1000).rounded()))
    }

    @objc private func openRules() {
        rulesWindowController.present(from: window, ignoreRules: currentState?.ignoreRules ?? [])
    }

    @objc private func ignoreFocusedApp() {
        coordinator.addFocusedAppToIgnoreList()
    }

    @objc private func changeDisplayBehavior() {
        let behavior: AppConfig.DisplayBehavior = displayDimOtherDisplaysButton.state == .on ? .dimOtherDisplays : .highlightOtherDisplays
        coordinator.setDisplayBehavior(behavior)
    }

    @objc private func toggleShortcutsEnabled() {
        coordinator.setShortcutsEnabled(shortcutsEnabledCheckbox.state == .on)
    }

    @objc private func recordToggleShortcut() {
        presentShortcutRecorder(for: .toggle)
    }

    @objc private func recordIncreaseShortcut() {
        presentShortcutRecorder(for: .increaseIntensity)
    }

    @objc private func recordDecreaseShortcut() {
        presentShortcutRecorder(for: .decreaseIntensity)
    }

    @objc private func clearToggleShortcut() {
        coordinator.clearShortcut(for: .toggle)
    }

    @objc private func clearIncreaseShortcut() {
        coordinator.clearShortcut(for: .increaseIntensity)
    }

    @objc private func clearDecreaseShortcut() {
        coordinator.clearShortcut(for: .decreaseIntensity)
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

    private func openAccessibilitySettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility"
        ]
        for urlString in urls {
            guard let url = URL(string: urlString) else { continue }
            if NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    private func presentShortcutRecorder(for kind: DimmerCoordinator.ShortcutKind) {
        shortcutRecorderWindowController.present(from: window) { [weak self] descriptor in
            guard let self, let descriptor else { return }
            self.coordinator.setShortcut(descriptor, for: kind)
        }
    }

    private func translatedKeyString(for keyCode: UInt32) -> String? {
        guard
            let inputSource = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
            let rawLayoutData = TISGetInputSourceProperty(inputSource, kTISPropertyUnicodeKeyLayoutData)
        else {
            return nil
        }

        let layoutData = unsafeBitCast(rawLayoutData, to: CFData.self)
        guard let keyboardLayout = CFDataGetBytePtr(layoutData) else {
            return nil
        }

        var deadKeyState: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)

        let status = UCKeyTranslate(
            UnsafePointer(keyboardLayout).withMemoryRebound(to: UCKeyboardLayout.self, capacity: 1) { $0 },
            UInt16(keyCode),
            UInt16(kUCKeyActionDisplay),
            0,
            UInt32(LMGetKbdType()),
            OptionBits(kUCKeyTranslateNoDeadKeysBit),
            &deadKeyState,
            characters.count,
            &length,
            &characters
        )

        guard status == noErr, length > 0 else {
            return nil
        }

        return String(utf16CodeUnits: characters, count: Int(length)).uppercased()
    }
}

private final class SettingsWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.type == .keyDown, event.modifierFlags.intersection(.deviceIndependentFlagsMask) == [.command], event.charactersIgnoringModifiers == "w" {
            close()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

private final class PermissionDragGuideView: NSView {
    init(appURL: URL) {
        super.init(frame: NSRect(x: 0, y: 0, width: 440, height: 92))
        translatesAutoresizingMaskIntoConstraints = false

        let hint = NSTextField(labelWithString: "Drag this app into the Accessibility list if YabaiDimmer is missing after you remove the stale entry.")
        hint.font = .systemFont(ofSize: 12, weight: .regular)
        hint.textColor = .secondaryLabelColor
        hint.maximumNumberOfLines = 2
        hint.lineBreakMode = .byWordWrapping
        hint.translatesAutoresizingMaskIntoConstraints = false

        let dragView = AppBundleDragView(appURL: appURL)
        dragView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(hint)
        addSubview(dragView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 440),
            heightAnchor.constraint(equalToConstant: 92),

            hint.leadingAnchor.constraint(equalTo: leadingAnchor),
            hint.trailingAnchor.constraint(equalTo: trailingAnchor),
            hint.topAnchor.constraint(equalTo: topAnchor),

            dragView.leadingAnchor.constraint(equalTo: leadingAnchor),
            dragView.trailingAnchor.constraint(equalTo: trailingAnchor),
            dragView.topAnchor.constraint(equalTo: hint.bottomAnchor, constant: 10),
            dragView.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }
}

private final class AppBundleDragView: NSView, NSPasteboardItemDataProvider, NSDraggingSource {
    private let appURL: URL
    private let rowView = NSView()

    init(appURL: URL) {
        self.appURL = appURL
        super.init(frame: .zero)
        setup()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        let pasteboardItem = NSPasteboardItem()
        pasteboardItem.setDataProvider(self, forTypes: [.fileURL])

        let draggingItem = NSDraggingItem(pasteboardWriter: pasteboardItem)
        draggingItem.setDraggingFrame(rowView.frame, contents: draggingImage())

        let session = beginDraggingSession(with: [draggingItem], event: event, source: self)
        session.animatesToStartingPositionsOnCancelOrFail = true
    }

    func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
        guard type == .fileURL else { return }
        item.setData(appURL.dataRepresentation, forType: .fileURL)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        .copy
    }

    private func setup() {
        wantsLayer = true

        rowView.translatesAutoresizingMaskIntoConstraints = false
        rowView.wantsLayer = true
        rowView.layer?.cornerRadius = 8
        rowView.layer?.borderWidth = 1
        rowView.layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.3).cgColor
        rowView.layer?.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.78).cgColor
        addSubview(rowView)

        let icon = NSWorkspace.shared.icon(forFile: appURL.path)
        icon.size = NSSize(width: 26, height: 26)
        let iconView = NSImageView(image: icon)
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.imageScaling = .scaleProportionallyUpOrDown
        rowView.addSubview(iconView)

        let title = NSTextField(labelWithString: appURL.deletingPathExtension().lastPathComponent)
        title.font = .systemFont(ofSize: 14, weight: .semibold)
        title.translatesAutoresizingMaskIntoConstraints = false
        rowView.addSubview(title)

        let subtitle = NSTextField(labelWithString: appURL.path)
        subtitle.font = .systemFont(ofSize: 11, weight: .regular)
        subtitle.textColor = .secondaryLabelColor
        subtitle.lineBreakMode = .byTruncatingMiddle
        subtitle.translatesAutoresizingMaskIntoConstraints = false
        rowView.addSubview(subtitle)

        NSLayoutConstraint.activate([
            rowView.leadingAnchor.constraint(equalTo: leadingAnchor),
            rowView.trailingAnchor.constraint(equalTo: trailingAnchor),
            rowView.topAnchor.constraint(equalTo: topAnchor),
            rowView.bottomAnchor.constraint(equalTo: bottomAnchor),

            iconView.leadingAnchor.constraint(equalTo: rowView.leadingAnchor, constant: 10),
            iconView.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 26),
            iconView.heightAnchor.constraint(equalToConstant: 26),

            title.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10),
            title.trailingAnchor.constraint(equalTo: rowView.trailingAnchor, constant: -12),
            title.topAnchor.constraint(equalTo: rowView.topAnchor, constant: 7),

            subtitle.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            subtitle.trailingAnchor.constraint(equalTo: title.trailingAnchor),
            subtitle.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 1)
        ])
    }

    private func draggingImage() -> NSImage {
        layoutSubtreeIfNeeded()
        let image = NSImage(size: rowView.bounds.size)
        guard let representation = rowView.bitmapImageRepForCachingDisplay(in: rowView.bounds) else {
            return NSWorkspace.shared.icon(forFile: appURL.path)
        }
        rowView.cacheDisplay(in: rowView.bounds, to: representation)
        image.addRepresentation(representation)
        return image
    }
}

private extension NSColor {
    convenience init?(hex: String) {
        var value = hex
        if value.hasPrefix("#") {
            value.removeFirst()
        }

        guard value.count == 6 else { return nil }
        var raw: UInt64 = 0
        guard Scanner(string: value).scanHexInt64(&raw) else { return nil }

        self.init(
            red: CGFloat((raw & 0xFF0000) >> 16) / 255.0,
            green: CGFloat((raw & 0x00FF00) >> 8) / 255.0,
            blue: CGFloat(raw & 0x0000FF) / 255.0,
            alpha: 1.0
        )
    }

    var hexString: String {
        let color = usingColorSpace(.deviceRGB) ?? self
        return String(
            format: "#%02X%02X%02X",
            Int((color.redComponent * 255.0).rounded()),
            Int((color.greenComponent * 255.0).rounded()),
            Int((color.blueComponent * 255.0).rounded())
        )
    }
}
