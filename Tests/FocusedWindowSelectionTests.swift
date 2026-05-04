import CoreGraphics
import XCTest
@testable import YabaiDimmerCore

final class FocusedWindowSelectionTests: XCTestCase {
    func testFocusedAuxiliaryPopoverUsesContainingMainWindowAsPrimaryDimmingGroup() {
        let mainWindow = WindowSnapshot(
            id: 1,
            frame: CGRect(x: 226, y: 23, width: 981, height: 1735),
            title: "Today",
            subrole: "AXStandardWindow"
        )
        let whenPopover = WindowSnapshot(
            id: 2,
            frame: CGRect(x: 160, y: 832, width: 575, height: 710),
            title: "When",
            subrole: "AXUnknown"
        )

        let selected = FocusedWindowSelector.select(
            focusedWindow: whenPopover,
            appWindows: [mainWindow, whenPopover]
        )

        XCTAssertEqual(selected, mainWindow)
    }
}
