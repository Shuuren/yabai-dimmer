import AppKit
import Foundation

@MainActor
public final class DimmerCoordinator {
    public struct SettingsState: Equatable, Sendable {
        public var enabled: Bool
        public var accessibilityGranted: Bool
        public var configPath: String
        public var logPath: String
        public var stateDescription: String
        public var opacity: Double
        public var focusedAppName: String?
        public var focusedBundleID: String?
        public var ignoreRules: [IgnoreRule]
    }

    public var onSettingsStateChange: ((SettingsState) -> Void)?

    private let configService: ConfigService
    private let diagnostics: DiagnosticsService
    private let overlayService: OverlayService
    private let accessibilityService: AccessibilityService
    private let yabaiHintService: YabaiHintService
    private let modifierKeyMonitor: ModifierKeyMonitor
    private let log: AppLogger

    private var pauseUntil: Date?
    private var isFnKeyHeld = false
    private var isSpaceTransitionSuppressed = false
    private var focusedWindow: FocusedWindowSnapshot?
    private var lastYabaiHintAt: Date?
    private var hasRequestedAccessibilityPromptThisLaunch = false

    public init() {
        let diagnostics = DiagnosticsService()
        self.diagnostics = diagnostics
        self.configService = ConfigService(diagnostics: diagnostics)
        self.overlayService = OverlayService()
        self.accessibilityService = AccessibilityService()
        self.yabaiHintService = YabaiHintService()
        self.modifierKeyMonitor = ModifierKeyMonitor()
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
            self?.reevaluate(source: "config_change", animated: false)
        }
        accessibilityService.onPermissionChange = { [weak self] granted in
            guard let self else { return }
            Task { await self.diagnostics.update(accessibilityGranted: granted) }
            self.reevaluate(source: "permission_change", animated: false)
        }
        accessibilityService.onFocusedWindowChange = { [weak self] snapshot in
            self?.focusedWindow = snapshot
            self?.reevaluate(source: "focused_window", animated: true)
        }
        yabaiHintService.onMessage = { [weak self] message in
            self?.handle(message: message)
        }
        modifierKeyMonitor.onFunctionKeyChange = { [weak self] isPressed in
            self?.isFnKeyHeld = isPressed
            self?.reevaluate(source: "fn_key", animated: true)
        }

        Task {
            await configService.start()
            accessibilityService.start()
            yabaiHintService.start()
            modifierKeyMonitor.start()
            await diagnostics.update(
                accessibilityGranted: accessibilityService.isTrusted,
                configValid: configService.lastError == nil,
                usingYabaiHints: configService.currentConfig.integration.useYabaiHints
            )
            self.reevaluate(source: "startup", animated: false)
            self.requestAccessibilityPromptIfNeeded(source: "startup")
        }
    }

    public func settingsState() -> SettingsState {
        let stateDescription: String
        switch StateEvaluator.evaluate(
            config: configService.currentConfig,
            isAccessibilityTrusted: accessibilityService.isTrusted,
            focusedWindow: focusedWindow,
            pauseUntil: pauseUntil,
            isFnKeyHeld: isFnKeyHeld,
            isSpaceTransitionSuppressed: isSpaceTransitionSuppressed
        ).state {
        case .disabled:
            stateDescription = "Disabled"
        case let .suppressed(reasons):
            stateDescription = "Suppressed: \(reasons.map(\.rawValue).sorted().joined(separator: ", "))"
        case .active:
            stateDescription = "Active"
        }

        return SettingsState(
            enabled: configService.currentConfig.enabled,
            accessibilityGranted: accessibilityService.isTrusted,
            configPath: FileLocations.configFile.path,
            logPath: FileLocations.logsDirectory.path,
            stateDescription: stateDescription,
            opacity: configService.currentConfig.overlayStyle.opacity,
            focusedAppName: focusedWindow?.appName,
            focusedBundleID: focusedWindow?.bundleID,
            ignoreRules: configService.currentConfig.ignoreRules
        )
    }

    public func setEnabled(_ enabled: Bool) {
        var config = configService.currentConfig
        config.enabled = enabled
        save(config: config)
    }

    public func setDimOpacity(_ opacity: Double) {
        var config = configService.currentConfig
        config.overlayStyle.opacity = min(max(opacity, 0.0), 0.9)
        save(config: config)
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

    public func addFocusedAppToIgnoreList() {
        guard let bundleID = focusedWindow?.bundleID, bundleID != "unknown.bundle" else {
            return
        }
        addIgnoredBundleID(bundleID)
    }

    public func removeIgnoreRule(_ rule: IgnoreRule) {
        var config = configService.currentConfig
        config.ignoreRules.removeAll { $0 == rule }
        save(config: config)
    }

    public func pauseForFiveMinutes() {
        pauseUntil = Date().addingTimeInterval(300)
        reevaluate(source: "pause", animated: true)
    }

    public func reloadConfig() {
        do {
            try configService.reloadFromDisk()
            reevaluate(source: "manual_reload", animated: false)
        } catch {
            log.error("Manual config reload failed", metadata: ["error": error.localizedDescription])
        }
    }

    public func requestAccessibilityPrompt() {
        let granted = accessibilityService.requestPermissionPrompt()
        hasRequestedAccessibilityPromptThisLaunch = true
        if !granted {
            openAccessibilitySettings()
        }
        reevaluate(source: "permission_prompt", animated: false)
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
        case .pause:
            pauseUntil = Date().addingTimeInterval(TimeInterval(message.seconds ?? 300))
            reevaluate(source: "pause_signal", animated: true)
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
        case .windowFocused, .windowMoved, .windowResized, .windowDestroyed:
            accessibilityService.refreshNow(source: hintEvent.rawValue)
        }
    }

    private func save(config: AppConfig) {
        do {
            let data = try config.prettyJSONData()
            try data.write(to: FileLocations.configFile, options: .atomic)
            try configService.reloadFromDisk()
        } catch {
            log.error("Unable to persist updated config", metadata: ["error": error.localizedDescription])
        }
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
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func reevaluate(source: String, animated: Bool) {
        let config = configService.currentConfig
        let displays = NSScreen.screens.compactMap(\.displaySnapshot)
        let evaluation = StateEvaluator.evaluate(
            config: config,
            isAccessibilityTrusted: accessibilityService.isTrusted,
            focusedWindow: focusedWindow,
            pauseUntil: pauseUntil,
            isFnKeyHeld: isFnKeyHeld,
            isSpaceTransitionSuppressed: isSpaceTransitionSuppressed
        )

        if evaluation.shouldHideOverlays {
            overlayService.hideAll(animated: animated)
        } else {
            let plans = GeometryPlanner.makePlans(
                displays: displays,
                focusedWindow: evaluation.dimAllDisplays ? nil : focusedWindow,
                style: config.overlayStyle,
                hideAll: false
            )
            overlayService.apply(plans: plans, style: config.overlayStyle, animated: animated)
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
