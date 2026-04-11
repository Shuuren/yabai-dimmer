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

        let highlightRects = highlightRects(
            from: focusedWindow,
            style: style,
            focusMode: focusMode,
            displayBehavior: displayBehavior,
            displays: displays
        )

        return displays.map { display in
            let cutouts = highlightRects.filter { $0.intersects(display.frame) }
            return OverlayPlan(display: display, cutouts: cutouts, hidden: false)
        }
    }

    public static func highlightRects(
        from focusedWindow: FocusedWindowSnapshot,
        style: OverlayStyle,
        focusMode: AppConfig.FocusMode,
        displayBehavior: AppConfig.DisplayBehavior,
        displays: [DisplaySnapshot]
    ) -> [CGRect] {
        let primaryRect = focusedWindow.frame.insetBy(dx: -style.cutoutInset, dy: -style.cutoutInset)
        let candidateRects: [CGRect]
        switch focusMode {
        case .frontWindowOnly:
            candidateRects = [primaryRect]
        case .allFrontWindowsOfActiveApp:
            let appRects = focusedWindow.appWindows.map(\.frame)
            candidateRects = (appRects.isEmpty ? [focusedWindow.frame] : appRects)
                .map { $0.insetBy(dx: -style.cutoutInset, dy: -style.cutoutInset) }
        }

        guard displayBehavior == .dimOtherDisplays else {
            return candidateRects
        }

        guard let focusedDisplayID = displayIdentifier(for: focusedWindow.frame, in: displays) else {
            return [primaryRect]
        }

        return candidateRects.filter { rect in
            displayIdentifier(for: rect, in: displays) == focusedDisplayID
        }
    }

    public static func displayIdentifier(for frame: CGRect, in displays: [DisplaySnapshot]) -> String? {
        displays
            .map { display in
                (display.identifier, frame.intersection(display.frame).area)
            }
            .max(by: { $0.1 < $1.1 })?
            .0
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

private extension CGRect {
    var area: CGFloat {
        width * height
    }
}
