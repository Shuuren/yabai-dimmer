import AppKit
import Foundation

@MainActor
public final class DimmerCoordinator {
    public enum ShortcutKind: String, CaseIterable, Sendable {
        case toggle
        case increaseIntensity
        case decreaseIntensity
    }

    public struct SettingsState: Equatable, Sendable {
        public var enabled: Bool
        public var accessibilityGranted: Bool
        public var configPath: String
        public var logPath: String
        public var stateDescription: String
        public var opacity: Double
        public var dimColorHex: String
        public var showMenuBarIcon: Bool
        public var launchAtLogin: Bool
        public var focusMode: AppConfig.FocusMode
        public var displayBehavior: AppConfig.DisplayBehavior
        public var animationDelayMs: Int
        public var animationDurationMs: Int
        public var focusedAppName: String?
        public var focusedBundleID: String?
        public var ignoreRules: [IgnoreRule]
        public var shortcutsEnabled: Bool
        public var shortcuts: AppConfig.Shortcuts
    }

    public var onSettingsStateChange: ((SettingsState) -> Void)?
    public var onShowSettingsRequested: (() -> Void)?
    public var onAccessibilityGuideRequested: (() -> Void)?

    private let configService: ConfigService
    private let diagnostics: DiagnosticsService
    private let overlayService: OverlayService
    private let accessibilityService: AccessibilityService
    private let yabaiHintService: YabaiHintService
    private let modifierKeyMonitor: ModifierKeyMonitor
    private let catalogService: ApplicationCatalogService
    private let loginItemService: LoginItemService
    private let hotKeyService: HotKeyService
    private let log: AppLogger

    private var pauseUntil: Date?
    private var isFnKeyHeld = false
    private var isSpaceTransitionSuppressed = false
    private var focusedWindow: FocusedWindowSnapshot?
    private var lastYabaiHintAt: Date?
    private var hasRequestedAccessibilityPromptThisLaunch = false
    private var focusStabilizationWorkItem: DispatchWorkItem?
    private var showOverlayWorkItem: DispatchWorkItem?
    private var overlayVisible = false

    public init() {
        let diagnostics = DiagnosticsService()
        self.diagnostics = diagnostics
        self.configService = ConfigService(diagnostics: diagnostics)
        self.overlayService = OverlayService()
        self.accessibilityService = AccessibilityService()
        self.yabaiHintService = YabaiHintService()
        self.modifierKeyMonitor = ModifierKeyMonitor()
        self.catalogService = ApplicationCatalogService()
        self.loginItemService = LoginItemService()
        self.hotKeyService = HotKeyService()
        self.log = AppLogger.make(category: "lifecycle", router: .shared)
    }

    public func start() {
        let fileLogStore = FileLogStore()
        Task {
            _ = await LogRouter.shared.addSink { entry in
                await fileLogStore.append(entry)
            }
            _ = await LogRouter.shared.addSink { [diagnostics] entry in
                await diagnostics.record(entry)
            }
        }

        configService.onConfigChange = { [weak self] _ in
            self?.syncServicesFromConfig()
            self?.reevaluate(source: "config_change", animated: false)
        }
        accessibilityService.onPermissionChange = { [weak self] granted in
            guard let self else { return }
            Task { await self.diagnostics.update(accessibilityGranted: granted) }
            self.reevaluate(source: "permission_change", animated: false)
        }
        accessibilityService.onFocusedWindowChange = { [weak self] snapshot in
            self?.handleFocusedWindowCandidate(snapshot)
        }
        yabaiHintService.onMessage = { [weak self] message in
            self?.handle(message: message)
        }
        modifierKeyMonitor.onFunctionKeyChange = { [weak self] isPressed in
            self?.isFnKeyHeld = isPressed
            self?.reevaluate(source: "fn_key", animated: true)
        }
        hotKeyService.onAction = { [weak self] action in
            switch action {
            case .toggle:
                self?.toggleEnabled()
            case .increaseIntensity:
                self?.adjustDimOpacity(delta: 0.2)
            case .decreaseIntensity:
                self?.adjustDimOpacity(delta: -0.2)
            }
        }

        Task {
            await configService.start()
            syncServicesFromConfig()
            accessibilityService.start()
            yabaiHintService.start()
            modifierKeyMonitor.start()
            await diagnostics.update(
                accessibilityGranted: accessibilityService.isTrusted,
                configValid: configService.lastError == nil,
                usingYabaiHints: configService.currentConfig.integration.useYabaiHints
            )
            self.reevaluate(source: "startup", animated: false)
        }
    }

    public func settingsState() -> SettingsState {
        let config = configService.currentConfig
        let stateDescription: String
        switch currentEvaluation().state {
        case .disabled:
            stateDescription = "Disabled"
        case let .suppressed(reasons):
            stateDescription = "Suppressed: \(reasons.map(\.rawValue).sorted().joined(separator: ", "))"
        case .active:
            stateDescription = "Active"
        }

        return SettingsState(
            enabled: config.enabled,
            accessibilityGranted: accessibilityService.isTrusted,
            configPath: FileLocations.configFile.path,
            logPath: FileLocations.logsDirectory.path,
            stateDescription: stateDescription,
            opacity: config.overlayStyle.opacity,
            dimColorHex: config.overlayStyle.dimColorHex,
            showMenuBarIcon: config.general.showMenuBarIcon,
            launchAtLogin: loginItemService.isEnabled,
            focusMode: config.focusMode,
            displayBehavior: config.displayBehavior,
            animationDelayMs: config.overlayStyle.animationDelayMs,
            animationDurationMs: config.overlayStyle.animationDurationMs,
            focusedAppName: focusedWindow?.appName,
            focusedBundleID: focusedWindow?.bundleID,
            ignoreRules: config.ignoreRules,
            shortcutsEnabled: config.shortcuts.enabled,
            shortcuts: config.shortcuts
        )
    }

    public func runningApplications() -> [AppCatalogEntry] {
        catalogService.runningApplications()
    }

    public func installedApplications() -> [AppCatalogEntry] {
        catalogService.installedApplications()
    }

    public func setEnabled(_ enabled: Bool) {
        updateConfig { $0.enabled = enabled }
    }

    public func toggleEnabled() {
        setEnabled(!configService.currentConfig.enabled)
    }

    public func setDimOpacity(_ opacity: Double) {
        updateConfig { $0.overlayStyle.opacity = min(max(opacity, 0.0), 1.0) }
    }

    public func adjustDimOpacity(delta: Double) {
        let current = configService.currentConfig.overlayStyle.opacity
        setDimOpacity(current + delta)
    }

    public func setDimColorHex(_ hex: String) {
        let trimmed = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updateConfig { $0.overlayStyle.dimColorHex = trimmed }
    }

    public func setAnimationDelayMs(_ value: Int) {
        updateConfig { $0.overlayStyle.animationDelayMs = min(max(value, 0), 3000) }
    }

    public func setShowMenuBarIcon(_ enabled: Bool) {
        updateConfig { $0.general.showMenuBarIcon = enabled }
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        switch loginItemService.setEnabled(enabled) {
        case let .success(actualValue):
            updateConfig { $0.general.launchAtLogin = actualValue }
        case let .failure(error):
            log.error("Unable to update launch at login", metadata: ["error": error.localizedDescription])
            onSettingsStateChange?(settingsState())
        }
    }

    public func setFocusMode(_ focusMode: AppConfig.FocusMode) {
        updateConfig { $0.focusMode = focusMode }
    }

    public func setDisplayBehavior(_ behavior: AppConfig.DisplayBehavior) {
        updateConfig { $0.displayBehavior = behavior }
    }

    public func setShortcutsEnabled(_ enabled: Bool) {
        updateConfig { $0.shortcuts.enabled = enabled }
    }

    public func setShortcut(_ descriptor: ShortcutDescriptor, for kind: ShortcutKind) {
        updateConfig { config in
            switch kind {
            case .toggle:
                config.shortcuts.toggle = descriptor
            case .increaseIntensity:
                config.shortcuts.increaseIntensity = descriptor
            case .decreaseIntensity:
                config.shortcuts.decreaseIntensity = descriptor
            }
        }
    }

    public func clearShortcut(for kind: ShortcutKind) {
        updateConfig { config in
            switch kind {
            case .toggle:
                config.shortcuts.toggle = nil
            case .increaseIntensity:
                config.shortcuts.increaseIntensity = nil
            case .decreaseIntensity:
                config.shortcuts.decreaseIntensity = nil
            }
        }
    }

    public func addIgnoredBundleID(_ bundleID: String) {
        let trimmed = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        var config = configService.currentConfig
        let rule = IgnoreRule(type: .bundleId, pattern: trimmed)
        guard !config.ignoreRules.contains(rule) else { return }
        config.ignoreRules.append(rule)
        save(config: config)
    }

    public func addIgnoredApp(_ entry: AppCatalogEntry) {
        addIgnoredBundleID(entry.bundleID)
    }

    public func addFocusedAppToIgnoreList() {
        guard let bundleID = focusedWindow?.bundleID, bundleID != "unknown.bundle" else {
            return
        }
        addIgnoredBundleID(bundleID)
    }

    public func removeIgnoreRule(_ rule: IgnoreRule) {
        updateConfig { config in
            config.ignoreRules.removeAll { $0 == rule }
        }
    }

    public func pauseForFiveMinutes() {
        pauseUntil = Date().addingTimeInterval(300)
        reevaluate(source: "pause", animated: true)
    }

    public func reloadConfig() {
        do {
            try configService.reloadFromDisk()
            syncServicesFromConfig()
            reevaluate(source: "manual_reload", animated: false)
        } catch {
            log.error("Manual config reload failed", metadata: ["error": error.localizedDescription])
        }
    }

    public func requestAccessibilityPrompt() {
        NSApp.activate(ignoringOtherApps: true)
        let granted = accessibilityService.requestPermissionPrompt()
        hasRequestedAccessibilityPromptThisLaunch = true
        if !granted {
            openAccessibilitySettings()
            onAccessibilityGuideRequested?()
        }
        reevaluate(source: "permission_prompt", animated: false)
        schedulePermissionRefreshes(source: "permission_prompt")
    }

    public func openConfigFolder() {
        NSWorkspace.shared.open(FileLocations.appSupportDirectory)
    }

    public func openLogsFolder() {
        NSWorkspace.shared.open(FileLocations.logsDirectory)
    }

    public func diagnosticsJSON(completion: @escaping (String) -> Void) {
        Task {
            let text = (try? await diagnostics.currentSnapshotJSON()) ?? "{\n  \"error\": \"unable to encode diagnostics\"\n}"
            completion(text)
        }
    }

    private func updateConfig(_ mutation: (inout AppConfig) -> Void) {
        var config = configService.currentConfig
        mutation(&config)
        save(config: config)
    }

    private func handleFocusedWindowCandidate(_ snapshot: FocusedWindowSnapshot?) {
        focusStabilizationWorkItem?.cancel()
        let delay = stabilizationDelay(for: snapshot)
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.focusedWindow = snapshot
            self.reevaluate(source: "focused_window", animated: true)
        }
        focusStabilizationWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    private func stabilizationDelay(for snapshot: FocusedWindowSnapshot?) -> TimeInterval {
        guard let snapshot else {
            return 0.12
        }
        if snapshot.primaryWindow.isLikelyAuxiliary {
            return 0.12
        }
        return 0.03
    }

    private func handle(message: YabaiBridgeMessage) {
        lastYabaiHintAt = message.sentAt

        switch message.action {
        case .status:
            reevaluate(source: "status", animated: false)
        case .reloadConfig:
            reloadConfig()
        case .enable:
            setEnabled(true)
        case .disable:
            setEnabled(false)
        case .toggle:
            toggleEnabled()
        case .pause:
            pauseUntil = Date().addingTimeInterval(TimeInterval(message.seconds ?? 300))
            reevaluate(source: "pause_signal", animated: true)
        case .showSettings:
            onShowSettingsRequested?()
        case .requestAccessibility:
            requestAccessibilityPrompt()
        case .increaseIntensity:
            adjustDimOpacity(delta: 0.2)
        case .decreaseIntensity:
            adjustDimOpacity(delta: -0.2)
        case .signal:
            if let event = message.event {
                handle(hintEvent: event)
            }
        }
    }

    private func handle(hintEvent: YabaiHintEvent) {
        Task { await diagnostics.update(yabaiHintsAvailable: true, lastYabaiHintAt: lastYabaiHintAt) }

        switch hintEvent {
        case .spaceChanged, .displayChanged:
            isSpaceTransitionSuppressed = configService.currentConfig.suppressions.hideDuringSpaceTransitions
            reevaluate(source: hintEvent.rawValue, animated: false)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self else { return }
                self.isSpaceTransitionSuppressed = false
                self.accessibilityService.refreshNow(source: hintEvent.rawValue)
                self.reevaluate(source: "\(hintEvent.rawValue)_settled", animated: true)
            }
        case .windowFocused, .windowResized:
            accessibilityService.refreshNow(source: hintEvent.rawValue)
        case .windowMoved, .windowDestroyed:
            accessibilityService.refreshNow(source: hintEvent.rawValue)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                self?.accessibilityService.refreshNow(source: "\(hintEvent.rawValue)_settled")
            }
        }
    }

    private func save(config: AppConfig) {
        do {
            let data = try config.prettyJSONData()
            try data.write(to: FileLocations.configFile, options: .atomic)
            try configService.reloadFromDisk()
            syncServicesFromConfig()
        } catch {
            log.error("Unable to persist updated config", metadata: ["error": error.localizedDescription])
        }
    }

    private func syncServicesFromConfig() {
        let config = configService.currentConfig
        hotKeyService.configure(enabled: config.shortcuts.enabled, shortcuts: config.shortcuts)
    }

    private func requestAccessibilityPromptIfNeeded(source: String) {
        guard configService.currentConfig.integration.useAccessibility else { return }
        guard !accessibilityService.isTrusted else { return }
        guard !hasRequestedAccessibilityPromptThisLaunch else { return }

        hasRequestedAccessibilityPromptThisLaunch = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self else { return }
            let granted = self.accessibilityService.requestPermissionPrompt()
            if !granted {
                self.openAccessibilitySettings()
            }
            self.reevaluate(source: "\(source)_prompted", animated: false)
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

    private func schedulePermissionRefreshes(source: String) {
        for delay in [0.8, 2.0, 4.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self else { return }
                self.accessibilityService.refreshNow(source: "\(source)_refresh")
                self.reevaluate(source: "\(source)_refresh", animated: false)
            }
        }
    }

    private func currentEvaluation() -> StateEvaluation {
        StateEvaluator.evaluate(
            config: configService.currentConfig,
            isAccessibilityTrusted: accessibilityService.isTrusted,
            focusedWindow: focusedWindow,
            pauseUntil: pauseUntil,
            isFnKeyHeld: isFnKeyHeld,
            isSpaceTransitionSuppressed: isSpaceTransitionSuppressed
        )
    }

    private func reevaluate(source: String, animated: Bool) {
        let config = configService.currentConfig
        let displays = NSScreen.screens.compactMap(\.displaySnapshot)
        let evaluation = currentEvaluation()

        if evaluation.shouldHideOverlays {
            showOverlayWorkItem?.cancel()
            overlayService.hideAll(animated: animated)
            overlayVisible = false
        } else {
            let plans = GeometryPlanner.makePlans(
                displays: displays,
                focusedWindow: evaluation.dimAllDisplays ? nil : focusedWindow,
                style: config.overlayStyle,
                hideAll: false,
                focusMode: config.focusMode,
                displayBehavior: config.displayBehavior
            )

            let applyPlans = { [weak self] in
                guard let self else { return }
                self.overlayService.apply(plans: plans, style: config.overlayStyle, animated: animated)
                self.overlayVisible = true
            }

            showOverlayWorkItem?.cancel()
            if !overlayVisible && config.overlayStyle.animationDelayMs > 0 {
                let workItem = DispatchWorkItem(block: applyPlans)
                showOverlayWorkItem = workItem
                DispatchQueue.main.asyncAfter(
                    deadline: .now() + .milliseconds(config.overlayStyle.animationDelayMs),
                    execute: workItem
                )
            } else {
                applyPlans()
            }
        }

        let stateDescription: String
        switch evaluation.state {
        case .disabled:
            stateDescription = "disabled"
        case let .suppressed(reasons):
            stateDescription = "suppressed(\(reasons.map(\.rawValue).sorted().joined(separator: ",")))"
        case .active:
            stateDescription = evaluation.dimAllDisplays ? "active(dim_all)" : "active(cutout)"
        }

        Task {
            await diagnostics.update(
                enabled: config.enabled,
                stateDescription: stateDescription,
                accessibilityGranted: accessibilityService.isTrusted,
                focusedWindow: focusedWindow,
                suppressionReasons: Array(evaluation.reasons).sorted(by: { $0.rawValue < $1.rawValue }),
                configValid: configService.lastError == nil,
                configError: configService.lastError?.localizedDescription,
                usingYabaiHints: config.integration.useYabaiHints,
                yabaiHintsAvailable: lastYabaiHintAt != nil,
                lastYabaiHintAt: lastYabaiHintAt,
                displayCount: displays.count
            )
        }

        onSettingsStateChange?(settingsState())
        log.trace("Reevaluated dimmer state", metadata: [
            "source": source,
            "state": stateDescription,
            "displayCount": String(displays.count),
            "focusedBundleID": focusedWindow?.bundleID ?? "none"
        ])
    }
}
