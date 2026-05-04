import CoreGraphics
import XCTest
@testable import YabaiDimmerCore

final class WindowServerGeometryTests: XCTestCase {
    func testUsesWindowServerMatchWithoutExpandingAccessibilityFrame() {
        let axWindows = [
            WindowSnapshot(frame: CGRect(x: 622, y: 291, width: 417, height: 485), title: "", subrole: "AXUnknown"),
            WindowSnapshot(frame: CGRect(x: 720, y: 31, width: 720, height: 869), title: "Today", subrole: "AXStandardWindow")
        ]
        let windowServerWindows = [
            WindowServerWindowSnapshot(
                id: 21875,
                pid: 744,
                frame: CGRect(x: 620, y: 289, width: 421, height: 489),
                title: "",
                layer: 0,
                alpha: 1,
                isOnScreen: true
            ),
            WindowServerWindowSnapshot(
                id: 21807,
                pid: 744,
                frame: CGRect(x: 720, y: 31, width: 720, height: 869),
                title: "Today",
                layer: 0,
                alpha: 1,
                isOnScreen: true
            )
        ]

        let resolved = WindowServerGeometryResolver.applyWindowServerFrames(
            to: axWindows,
            pid: 744,
            windowServerWindows: windowServerWindows
        )

        let resolvedByID = Dictionary(uniqueKeysWithValues: resolved.compactMap { window in
            window.id.map { ($0, window) }
        })
        XCTAssertEqual(resolvedByID[21875]?.frame, CGRect(x: 622, y: 291, width: 417, height: 485))
        XCTAssertEqual(resolvedByID[21807]?.frame, CGRect(x: 720, y: 31, width: 720, height: 869))
    }

    func testIgnoresTransparentUtilityWindowServerWindows() {
        let axWindows = [
            WindowSnapshot(frame: CGRect(x: 0, y: 860, width: 40, height: 40), title: "", subrole: "AXUnknown"),
            WindowSnapshot(frame: CGRect(x: 720, y: 31, width: 720, height: 869), title: "Today", subrole: "AXStandardWindow")
        ]
        let windowServerWindows = [
            WindowServerWindowSnapshot(
                id: 68,
                pid: 744,
                frame: CGRect(x: 0, y: 860, width: 40, height: 40),
                title: "",
                layer: 3,
                alpha: 0,
                isOnScreen: true
            ),
            WindowServerWindowSnapshot(
                id: 21807,
                pid: 744,
                frame: CGRect(x: 720, y: 31, width: 720, height: 869),
                title: "Today",
                layer: 0,
                alpha: 1,
                isOnScreen: true
            )
        ]

        let resolved = WindowServerGeometryResolver.applyWindowServerFrames(
            to: axWindows,
            pid: 744,
            windowServerWindows: windowServerWindows
        )

        XCTAssertEqual(resolved.count, 1)
        XCTAssertEqual(resolved[0].id, 21807)
    }

    func testDropsAccessibilitySnapshotsWithoutVisibleWindowServerBacking() {
        let axWindows = [
            WindowSnapshot(frame: CGRect(x: 622, y: 291, width: 417, height: 485), title: "", subrole: "AXUnknown")
        ]

        let resolved = WindowServerGeometryResolver.applyWindowServerFrames(
            to: axWindows,
            pid: 744,
            windowServerWindows: []
        )

        XCTAssertTrue(resolved.isEmpty)
        XCTAssertNil(WindowServerGeometryResolver.bestMatchingWindow(for: axWindows[0], in: resolved))
    }
}
