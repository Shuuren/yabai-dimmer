import CoreGraphics
import XCTest
@testable import YabaiDimmerCore

final class GeometryPlannerTests: XCTestCase {
    func testFocusedWindowGetsSingleCutoutOnMatchingDisplay() {
        let displays = [
            DisplaySnapshot(identifier: "1", frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 860)),
            DisplaySnapshot(identifier: "2", frame: CGRect(x: 1440, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 1440, y: 0, width: 1440, height: 860))
        ]
        let focused = FocusedWindowSnapshot(pid: 1, bundleID: "com.example.app", appName: "Example", frame: CGRect(x: 1500, y: 100, width: 600, height: 400))

        let plans = GeometryPlanner.makePlans(displays: displays, focusedWindow: focused, style: .defaultStyle, hideAll: false)

        XCTAssertNil(plans[0].cutout)
        XCTAssertEqual(plans[1].cutout, focused.frame)
    }

    func testHideAllProducesHiddenPlans() {
        let displays = [
            DisplaySnapshot(identifier: "1", frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 860))
        ]

        let plans = GeometryPlanner.makePlans(displays: displays, focusedWindow: nil, style: .defaultStyle, hideAll: true)
        XCTAssertEqual(plans.count, 1)
        XCTAssertTrue(plans[0].hidden)
    }
}

