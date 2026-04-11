import Foundation

public enum StateEvaluator {
    public static func evaluate(
        config: AppConfig,
        isAccessibilityTrusted: Bool,
        focusedWindow: FocusedWindowSnapshot?,
        pauseUntil: Date?,
        isFnKeyHeld: Bool,
        isSpaceTransitionSuppressed: Bool,
        now: Date = Date()
    ) -> StateEvaluation {
        guard config.enabled else {
            return StateEvaluation(state: .disabled, shouldHideOverlays: true, dimAllDisplays: false)
        }

        var reasons = Set<SuppressionReason>()

        if config.integration.useAccessibility && !isAccessibilityTrusted {
            reasons.insert(.accessibilityUnavailable)
        }

        if let pauseUntil, pauseUntil > now {
            reasons.insert(.paused)
        }

        if isFnKeyHeld && config.suppressions.holdFnToSuspend {
            reasons.insert(.fnHeld)
        }

        if isSpaceTransitionSuppressed && config.suppressions.hideDuringSpaceTransitions {
            reasons.insert(.spaceTransition)
        }

        if let focusedWindow, config.shouldIgnore(bundleID: focusedWindow.bundleID) {
            reasons.insert(.ignoredApp)
        }

        if focusedWindow == nil && config.suppressions.hideWhenNoFocusedWindow {
            reasons.insert(.missingFocusedWindow)
        }

        if !reasons.isEmpty {
            return StateEvaluation(
                state: .suppressed(reasons),
                shouldHideOverlays: true,
                dimAllDisplays: false,
                reasons: reasons
            )
        }

        return StateEvaluation(
            state: .active,
            shouldHideOverlays: false,
            dimAllDisplays: focusedWindow == nil,
            reasons: []
        )
    }
}

