import XCTest
@testable import YabaiDimmerCore

final class AppConfigTests: XCTestCase {
    func testDefaultConfigValidates() throws {
        XCTAssertNoThrow(try AppConfig.default.validated())
    }

    func testInvalidOpacityFailsValidation() {
        var config = AppConfig.default
        config.overlayStyle.opacity = 1.2
        XCTAssertThrowsError(try config.validated())
    }

    func testInvalidDelayFailsValidation() {
        var config = AppConfig.default
        config.overlayStyle.animationDelayMs = 3200
        XCTAssertThrowsError(try config.validated())
    }

    func testRegexIgnoreRuleMatches() throws {
        let rule = IgnoreRule(type: .bundleIdRegex, pattern: "^com\\.apple\\.")
        try rule.validate()
        XCTAssertTrue(rule.matches(bundleID: "com.apple.finder"))
        XCTAssertFalse(rule.matches(bundleID: "org.mozilla.firefox"))
    }

    func testBundleIDIgnoreRuleMatchesExactly() throws {
        let rule = IgnoreRule(type: .bundleId, pattern: "com.apple.finder")
        try rule.validate()
        XCTAssertTrue(rule.matches(bundleID: "com.apple.finder"))
        XCTAssertFalse(rule.matches(bundleID: "com.apple.Terminal"))
    }
}
