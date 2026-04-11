import AppKit
import Carbon.HIToolbox
import YabaiDimmerCore

@MainActor
final class SettingsWindowController: NSWindowController {
    private enum Tab: Int, CaseIterable {
        case general
        case advanced
        case displays
        case shortcuts

        var title: String {
            switch self {
            case .general: return "General"
            case .advanced: return "Advanced"
            case .displays: return "Displays"
            case .shortcuts: return "Shortcuts"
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
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 560),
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

        let titleLabel = NSTextField(labelWithString: "YabaiDimmer Settings")
        titleLabel.font = .systemFont(ofSize: 24, weight: .semibold)
        stateLabel.font = .systemFont(ofSize: 13, weight: .medium)
        accessibilityLabel.textColor = .secondaryLabelColor

        grantAccessButton.bezelStyle = .rounded
        grantAccessButton.target = self
        grantAccessButton.action = #selector(requestAccessibility)

        tabControl.selectedSegment = 0
        tabControl.target = self
        tabControl.action = #selector(changeTab)

        tabContainer.translatesAutoresizingMaskIntoConstraints = false

        let diagnosticsButton = makeButton(title: "Show Diagnostics", action: #selector(showDiagnostics))
        let reloadButton = makeButton(title: "Reload Config", action: #selector(reloadConfig))
        let openConfigButton = makeButton(title: "Open Config Folder", action: #selector(openConfigFolder))
        let openLogsButton = makeButton(title: "Open Logs Folder", action: #selector(openLogsFolder))

        let footer = NSStackView(views: [reloadButton, openConfigButton, openLogsButton, diagnosticsButton])
        footer.orientation = .horizontal
        footer.spacing = 10
        footer.alignment = .centerY

        let stack = NSStackView(views: [
            titleLabel,
            stateLabel,
            accessibilityLabel,
            grantAccessButton,
            tabControl,
            tabContainer,
            footer
        ])
        stack.orientation = .vertical
        stack.spacing = 16
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -24),
            tabContainer.widthAnchor.constraint(equalTo: stack.widthAnchor),
            tabContainer.heightAnchor.constraint(greaterThanOrEqualToConstant: 320),
            grantAccessButton.leadingAnchor.constraint(equalTo: stack.leadingAnchor)
        ])

        buildGeneralTab()
        buildAdvancedTab()
        buildDisplaysTab()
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

        rulesButton.bezelStyle = .rounded
        rulesButton.target = self
        rulesButton.action = #selector(openRules)

        ignoreFocusedButton.bezelStyle = .rounded
        ignoreFocusedButton.target = self
        ignoreFocusedButton.action = #selector(ignoreFocusedApp)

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
            delaySlider,
            separator(),
            rulesButton,
            ignoreFocusedButton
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
