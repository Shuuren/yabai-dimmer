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

        let plans = GeometryPlanner.makePlans(
            displays: displays,
            focusedWindow: focused,
            style: .defaultStyle,
            hideAll: false,
            focusMode: .frontWindowOnly,
            displayBehavior: .dimOtherDisplays
        )

        XCTAssertEqual(plans[0].cutouts, [])
        XCTAssertEqual(plans[1].cutouts, [focused.frame])
    }

    func testDisplayLocalRectFlipsTopLeftCoordinatesIntoOverlaySpace() {
        let display = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let globalFrame = CGRect(x: 260, y: 420, width: 420, height: 320)

        let localRect = GeometryPlanner.displayLocalRect(for: globalFrame, in: display)

        XCTAssertEqual(localRect.origin.x, 260)
        XCTAssertEqual(localRect.origin.y, 160)
        XCTAssertEqual(localRect.width, 420)
        XCTAssertEqual(localRect.height, 320)
    }

    func testDisplayLocalVisibleRectPreservesVisibleFrameCoordinates() {
        let display = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 869)

        let localRect = GeometryPlanner.displayLocalVisibleRect(for: visible, in: display)

        XCTAssertEqual(localRect.origin.x, 0)
        XCTAssertEqual(localRect.origin.y, 0)
        XCTAssertEqual(localRect.width, 1440)
        XCTAssertEqual(localRect.height, 869)
    }

    func testHideAllProducesHiddenPlans() {
        let displays = [
            DisplaySnapshot(identifier: "1", frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 860))
        ]

        let plans = GeometryPlanner.makePlans(
            displays: displays,
            focusedWindow: nil,
            style: .defaultStyle,
            hideAll: true,
            focusMode: .frontWindowOnly,
            displayBehavior: .dimOtherDisplays
        )
        XCTAssertEqual(plans.count, 1)
        XCTAssertTrue(plans[0].hidden)
    }

    func testAllFrontWindowsCanHighlightAcrossDisplays() {
        let displays = [
            DisplaySnapshot(identifier: "1", frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 860)),
            DisplaySnapshot(identifier: "2", frame: CGRect(x: 1440, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 1440, y: 0, width: 1440, height: 860))
        ]
        let appWindows = [
            WindowSnapshot(frame: CGRect(x: 120, y: 100, width: 500, height: 400)),
            WindowSnapshot(frame: CGRect(x: 1600, y: 140, width: 600, height: 500))
        ]
        let focused = FocusedWindowSnapshot(
            pid: 1,
            bundleID: "com.example.app",
            appName: "Example",
            frame: appWindows[0].frame,
            appWindows: appWindows
        )

        let plans = GeometryPlanner.makePlans(
            displays: displays,
            focusedWindow: focused,
            style: .defaultStyle,
            hideAll: false,
            focusMode: .allFrontWindowsOfActiveApp,
            displayBehavior: .highlightOtherDisplays
        )

        XCTAssertEqual(plans[0].cutouts, [appWindows[0].frame])
        XCTAssertEqual(plans[1].cutouts, [appWindows[1].frame])
    }
}
