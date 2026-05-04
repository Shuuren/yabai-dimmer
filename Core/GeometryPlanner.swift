import CoreGraphics
import Foundation

public enum GeometryPlanner {
    public static func makePlans(
        displays: [DisplaySnapshot],
        focusedWindow: FocusedWindowSnapshot?,
        style: OverlayStyle,
        hideAll: Bool,
        focusMode: AppConfig.FocusMode,
        displayBehavior: AppConfig.DisplayBehavior
    ) -> [OverlayPlan] {
        if hideAll {
            return displays.map { OverlayPlan(display: $0, cutouts: [], hidden: true) }
        }

        guard let focusedWindow else {
            return displays.map { OverlayPlan(display: $0, cutouts: [], hidden: false) }
        }

        guard intersectsAnyDisplay(focusedWindow.frame, displays: displays) else {
            return displays.map { OverlayPlan(display: $0, cutouts: [], hidden: true) }
        }

        let highlightEntries = highlightEntries(
            from: focusedWindow,
            style: style,
            focusMode: focusMode,
            displayBehavior: displayBehavior,
            displays: displays
        )

        return displays.map { display in
            let entries = highlightEntries.filter { $0.rect.intersects(display.frame) }
            let cutouts = entries.map(\.rect)
            return OverlayPlan(
                display: display,
                cutouts: cutouts,
                hidden: false,
                relativeWindowID: relativeWindowID(for: entries)
            )
        }
    }

    public static func highlightRects(
        from focusedWindow: FocusedWindowSnapshot,
        style: OverlayStyle,
        focusMode: AppConfig.FocusMode,
        displayBehavior: AppConfig.DisplayBehavior,
        displays: [DisplaySnapshot]
    ) -> [CGRect] {
        highlightEntries(
            from: focusedWindow,
            style: style,
            focusMode: focusMode,
            displayBehavior: displayBehavior,
            displays: displays
        ).map(\.rect)
    }

    private static func highlightEntries(
        from focusedWindow: FocusedWindowSnapshot,
        style: OverlayStyle,
        focusMode: AppConfig.FocusMode,
        displayBehavior: AppConfig.DisplayBehavior,
        displays: [DisplaySnapshot]
    ) -> [(window: WindowSnapshot, rect: CGRect)] {
        let primaryWindow = focusedWindow.primaryWindow
        let candidateRects: [CGRect]
        let candidateWindows: [WindowSnapshot]
        switch focusMode {
        case .frontWindowOnly:
            let auxiliaryWindows = focusedWindow.appWindows
                .filter { window in
                    !window.representsSameWindow(as: primaryWindow) &&
                        window.isLikelyAuxiliary(relativeTo: primaryWindow)
                }
            candidateWindows = [primaryWindow] + auxiliaryWindows
            candidateRects = candidateWindows
                .map { $0.frame.insetBy(dx: -style.cutoutInset, dy: -style.cutoutInset) }
        case .allFrontWindowsOfActiveApp:
            candidateWindows = focusedWindow.appWindows.isEmpty ? [primaryWindow] : focusedWindow.appWindows
            candidateRects = candidateWindows.map(\.frame)
                .map { $0.insetBy(dx: -style.cutoutInset, dy: -style.cutoutInset) }
        }
        let candidates = Array(zip(candidateWindows, candidateRects))

        guard displayBehavior == .dimOtherDisplays else {
            return candidates
        }

        guard let focusedDisplayID = displayIdentifier(for: focusedWindow.frame, in: displays) else {
            return [(primaryWindow, primaryWindow.frame.insetBy(dx: -style.cutoutInset, dy: -style.cutoutInset))]
        }

        return candidates.filter { _, rect in
            displayIdentifier(for: rect, in: displays) == focusedDisplayID
        }
    }

    public static func displayIdentifier(for frame: CGRect, in displays: [DisplaySnapshot]) -> String? {
        let bestMatch = displays
            .map { display in
                (display.identifier, frame.intersection(display.frame).area)
            }
            .max(by: { $0.1 < $1.1 })
        guard let bestMatch, bestMatch.1 > 0 else { return nil }
        return bestMatch.0
    }

    public static func displayLocalRect(for globalFrame: CGRect, in displayFrame: CGRect) -> CGRect {
        CGRect(
            x: globalFrame.origin.x - displayFrame.origin.x,
            y: displayFrame.maxY - globalFrame.maxY,
            width: globalFrame.width,
            height: globalFrame.height
        )
    }

    public static func displayLocalVisibleRect(for visibleFrame: CGRect, in displayFrame: CGRect) -> CGRect {
        CGRect(
            x: visibleFrame.origin.x - displayFrame.origin.x,
            y: visibleFrame.origin.y - displayFrame.origin.y,
            width: visibleFrame.width,
            height: visibleFrame.height
        )
    }
}

private func backmostWindowID(from windows: [WindowSnapshot]) -> Int? {
    windows
        .filter { $0.id != nil }
        .max { lhs, rhs in
            switch (lhs.zOrderIndex, rhs.zOrderIndex) {
            case let (lhsOrder?, rhsOrder?):
                return lhsOrder < rhsOrder
            case (nil, _?):
                return true
            case (_?, nil):
                return false
            case (nil, nil):
                return false
            }
        }?
        .id
}

private func relativeWindowID(for entries: [(window: WindowSnapshot, rect: CGRect)]) -> Int? {
    return backmostWindowID(from: entries.map(\.window))
}

private extension CGRect {
    var area: CGFloat {
        guard !isNull, !isEmpty else { return 0 }
        return width * height
    }
}

private func intersectsAnyDisplay(_ frame: CGRect, displays: [DisplaySnapshot]) -> Bool {
    displays.contains { !$0.frame.intersection(frame).isNull && !$0.frame.intersection(frame).isEmpty }
}
