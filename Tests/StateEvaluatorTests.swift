import XCTest
@testable import YabaiDimmerCore

final class StateEvaluatorTests: XCTestCase {
    func testDisabledConfigHidesOverlays() {
        var config = AppConfig.default
        config.enabled = false

        let evaluation = StateEvaluator.evaluate(
            config: config,
            isAccessibilityTrusted: true,
            focusedWindow: nil,
            pauseUntil: nil,
            isFnKeyHeld: false,
            isSpaceTransitionSuppressed: false
        )

        XCTAssertEqual(evaluation.state, .disabled)
        XCTAssertTrue(evaluation.shouldHideOverlays)
    }

    func testMissingFocusedWindowSuppressesWhenConfigured() {
        let evaluation = StateEvaluator.evaluate(
            config: .default,
            isAccessibilityTrusted: true,
            focusedWindow: nil,
            pauseUntil: nil,
            isFnKeyHeld: false,
            isSpaceTransitionSuppressed: false
        )

        XCTAssertEqual(evaluation.reasons, [.missingFocusedWindow])
        XCTAssertTrue(evaluation.shouldHideOverlays)
    }

    func testActiveStateWithoutFocusedWindowCanDimAllDisplays() {
        var config = AppConfig.default
        config.suppressions.hideWhenNoFocusedWindow = false

        let evaluation = StateEvaluator.evaluate(
            config: config,
            isAccessibilityTrusted: true,
            focusedWindow: nil,
            pauseUntil: nil,
            isFnKeyHeld: false,
            isSpaceTransitionSuppressed: false
        )

        XCTAssertEqual(evaluation.state, .active)
        XCTAssertTrue(evaluation.dimAllDisplays)
    }
}

