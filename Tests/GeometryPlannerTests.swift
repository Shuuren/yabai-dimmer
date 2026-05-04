import AppKit
import CoreGraphics
import XCTest
@testable import YabaiDimmerCore

final class GeometryPlannerTests: XCTestCase {
    func testDimmingOverlayLevelStaysBelowFloatingUtilities() {
        XCTAssertGreaterThan(OverlayWindowLevel.dimming.rawValue, NSWindow.Level.normal.rawValue)
        XCTAssertLessThan(OverlayWindowLevel.dimming.rawValue, NSWindow.Level.floating.rawValue)
    }

    func testContainedSmallFocusedWindowIsLikelyAuxiliaryToMainWindow() {
        let mainWindow = WindowSnapshot(
            id: 1,
            frame: CGRect(x: 120, y: 80, width: 980, height: 720),
            title: "Things",
            subrole: "AXStandardWindow"
        )
        let taskPopover = WindowSnapshot(
            id: 2,
            frame: CGRect(x: 420, y: 180, width: 360, height: 320),
            title: "Task",
            subrole: "AXStandardWindow"
        )

        XCTAssertTrue(taskPopover.isLikelyAuxiliary(relativeTo: mainWindow))
    }

    func testSeparateSmallWindowIsNotAuxiliaryWhenOutsideMainWindow() {
        let mainWindow = WindowSnapshot(
            id: 1,
            frame: CGRect(x: 120, y: 80, width: 980, height: 720),
            title: "Things",
            subrole: "AXStandardWindow"
        )
        let separateWindow = WindowSnapshot(
            id: 2,
            frame: CGRect(x: 1240, y: 120, width: 360, height: 320),
            title: "Checklist",
            subrole: "AXStandardWindow"
        )

        XCTAssertFalse(separateWindow.isLikelyAuxiliary(relativeTo: mainWindow))
    }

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

    func testSingleFocusedWindowUsesRelativePlacementWhenWindowIDIsKnown() {
        let displays = [
            DisplaySnapshot(identifier: "1", frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 860)),
            DisplaySnapshot(identifier: "2", frame: CGRect(x: 1440, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 1440, y: 0, width: 1440, height: 860))
        ]
        let focused = FocusedWindowSnapshot(
            id: 42,
            pid: 1,
            bundleID: "com.example.app",
            appName: "Example",
            frame: CGRect(x: 1500, y: 100, width: 600, height: 400)
        )

        let plans = GeometryPlanner.makePlans(
            displays: displays,
            focusedWindow: focused,
            style: .defaultStyle,
            hideAll: false,
            focusMode: .frontWindowOnly,
            displayBehavior: .dimOtherDisplays
        )

        XCTAssertNil(plans[0].relativeWindowID)
        XCTAssertEqual(plans[1].relativeWindowID, 42)
    }

    func testFrontWindowOnlyAlsoCutsOutContainedAuxiliaryAppWindow() {
        let displays = [
            DisplaySnapshot(identifier: "1", frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 860))
        ]
        let mainWindow = CGRect(x: 120, y: 80, width: 980, height: 720)
        let taskPopover = CGRect(x: 420, y: 180, width: 360, height: 320)
        let focused = FocusedWindowSnapshot(
            id: 1,
            pid: 1,
            bundleID: "com.culturedcode.ThingsMac",
            appName: "Things",
            frame: mainWindow,
            appWindows: [
                WindowSnapshot(id: 1, frame: mainWindow, title: "Things", subrole: "AXStandardWindow"),
                WindowSnapshot(id: 2, frame: taskPopover, title: "Task", subrole: "AXStandardWindow")
            ]
        )

        let plans = GeometryPlanner.makePlans(
            displays: displays,
            focusedWindow: focused,
            style: .defaultStyle,
            hideAll: false,
            focusMode: .frontWindowOnly,
            displayBehavior: .dimOtherDisplays
        )

        XCTAssertEqual(plans[0].cutouts, [mainWindow, taskPopover])
    }

    func testFrontWindowOnlyOrdersOverlayBelowBackmostHighlightedAppWindow() {
        let displays = [
            DisplaySnapshot(identifier: "1", frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 860))
        ]
        let mainWindow = CGRect(x: 120, y: 80, width: 980, height: 720)
        let taskPopover = CGRect(x: 420, y: 180, width: 360, height: 320)
        let focused = FocusedWindowSnapshot(
            id: 1,
            pid: 1,
            bundleID: "com.culturedcode.ThingsMac",
            appName: "Things",
            frame: mainWindow,
            appWindows: [
                WindowSnapshot(id: 2, frame: taskPopover, title: "When", subrole: "AXUnknown", zOrderIndex: 0),
                WindowSnapshot(id: 1, frame: mainWindow, title: "Things", subrole: "AXStandardWindow", zOrderIndex: 1)
            ],
            zOrderIndex: 1
        )

        let plans = GeometryPlanner.makePlans(
            displays: displays,
            focusedWindow: focused,
            style: .defaultStyle,
            hideAll: false,
            focusMode: .frontWindowOnly,
            displayBehavior: .dimOtherDisplays
        )

        XCTAssertEqual(plans[0].relativeWindowID, 1)
    }

    func testFrontWindowOnlyCutsOutContainedAuxiliaryWhenWindowIDsAreMissing() {
        let displays = [
            DisplaySnapshot(identifier: "1", frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 860))
        ]
        let mainWindow = CGRect(x: 720, y: 31, width: 720, height: 869)
        let taskPopover = CGRect(x: 622, y: 291, width: 417, height: 485)
        let focused = FocusedWindowSnapshot(
            pid: 744,
            bundleID: "com.culturedcode.ThingsMac",
            appName: "Things",
            frame: mainWindow,
            appWindows: [
                WindowSnapshot(frame: taskPopover, title: "", subrole: "AXUnknown"),
                WindowSnapshot(frame: mainWindow, title: "Today", subrole: "AXStandardWindow")
            ]
        )

        let plans = GeometryPlanner.makePlans(
            displays: displays,
            focusedWindow: focused,
            style: .defaultStyle,
            hideAll: false,
            focusMode: .frontWindowOnly,
            displayBehavior: .dimOtherDisplays
        )

        XCTAssertEqual(plans[0].cutouts, [mainWindow, taskPopover])
    }

    func testThingsAuxiliaryCutoutOverlapsMainCutoutForRendererIdempotence() {
        let mainWindow = CGRect(x: 720, y: 31, width: 720, height: 869)
        let taskPopover = CGRect(x: 622, y: 291, width: 417, height: 485)

        XCTAssertTrue(mainWindow.intersects(taskPopover))
        XCTAssertFalse(mainWindow.contains(taskPopover))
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

    func testFocusedWindowOutsideVisibleDisplaysHidesPlansWithoutStaleCutout() {
        let displays = [
            DisplaySnapshot(identifier: "1", frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 860))
        ]
        let movedAwayWindow = FocusedWindowSnapshot(
            pid: 1,
            bundleID: "com.example.app",
            appName: "Example",
            frame: CGRect(x: 2400, y: 100, width: 600, height: 400)
        )

        let plans = GeometryPlanner.makePlans(
            displays: displays,
            focusedWindow: movedAwayWindow,
            style: .defaultStyle,
            hideAll: false,
            focusMode: .frontWindowOnly,
            displayBehavior: .dimOtherDisplays
        )

        XCTAssertEqual(plans.count, 1)
        XCTAssertTrue(plans[0].hidden)
        XCTAssertEqual(plans[0].cutouts, [])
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
