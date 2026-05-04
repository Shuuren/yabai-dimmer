import XCTest
@testable import YabaiDimmerCore

final class AppConfigTests: XCTestCase {
    func testDefaultConfigValidates() throws {
        XCTAssertNoThrow(try AppConfig.default.validated())
    }

    func testDefaultConfigIncludesRemovablePhotosIgnoreRule() throws {
        let config = AppConfig.default
        let photosRule = IgnoreRule(type: .bundleId, pattern: "com.apple.Photos")

        XCTAssertTrue(config.ignoreRules.contains(photosRule))

        var editableConfig = config
        editableConfig.ignoreRules.removeAll { $0 == photosRule }
        XCTAssertFalse(editableConfig.ignoreRules.contains(photosRule))
        XCTAssertNoThrow(try editableConfig.validated())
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

    func testMissingShortcutsDecodeToDefaults() throws {
        let json = """
        {
          "schemaVersion": 1,
          "shortcuts": {
            "enabled": true
          }
        }
        """.data(using: .utf8)!

        let config = try JSONDecoder().decode(AppConfig.self, from: json)
        XCTAssertEqual(config.shortcuts.toggle, .toggleDefault)
        XCTAssertEqual(config.shortcuts.increaseIntensity, .increaseDefault)
        XCTAssertEqual(config.shortcuts.decreaseIntensity, .decreaseDefault)
    }

    func testNullShortcutRemainsClearedAfterDecode() throws {
        let json = """
        {
          "schemaVersion": 1,
          "shortcuts": {
            "enabled": true,
            "toggle": null,
            "increaseIntensity": null,
            "decreaseIntensity": null
          }
        }
        """.data(using: .utf8)!

        let config = try JSONDecoder().decode(AppConfig.self, from: json)
        XCTAssertNil(config.shortcuts.toggle)
        XCTAssertNil(config.shortcuts.increaseIntensity)
        XCTAssertNil(config.shortcuts.decreaseIntensity)
    }

    func testClearedShortcutRoundTripsAsNull() throws {
        var config = AppConfig.default
        config.shortcuts.toggle = nil
        config.shortcuts.increaseIntensity = nil
        config.shortcuts.decreaseIntensity = nil

        let data = try config.prettyJSONData()
        let raw = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(raw.contains(#""toggle" : null"#))
        XCTAssertTrue(raw.contains(#""increaseIntensity" : null"#))
        XCTAssertTrue(raw.contains(#""decreaseIntensity" : null"#))

        let decoded = try JSONDecoder().decode(AppConfig.self, from: data)
        XCTAssertNil(decoded.shortcuts.toggle)
        XCTAssertNil(decoded.shortcuts.increaseIntensity)
        XCTAssertNil(decoded.shortcuts.decreaseIntensity)
    }
}
