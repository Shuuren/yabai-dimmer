import XCTest
@testable import YabaiDimmerCore

final class YabaiBridgeMessageTests: XCTestCase {
    func testEncodeDecodeRoundTrip() throws {
        let original = YabaiBridgeMessage(action: .signal, event: .windowFocused, windowID: 42)
        let decoded = try YabaiBridgeMessage.decode(userInfo: try original.encodedUserInfo())

        XCTAssertEqual(decoded.action, original.action)
        XCTAssertEqual(decoded.event, original.event)
        XCTAssertEqual(decoded.windowID, original.windowID)
    }

    func testRequestAccessibilityActionRoundTrips() throws {
        let original = YabaiBridgeMessage(action: .requestAccessibility)
        let decoded = try YabaiBridgeMessage.decode(userInfo: try original.encodedUserInfo())

        XCTAssertEqual(decoded.action, .requestAccessibility)
    }
}
