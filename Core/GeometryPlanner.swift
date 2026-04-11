import CoreGraphics
import Foundation

public enum GeometryPlanner {
    public static func makePlans(
        displays: [DisplaySnapshot],
        focusedWindow: FocusedWindowSnapshot?,
        style: OverlayStyle,
        hideAll: Bool
    ) -> [OverlayPlan] {
        if hideAll {
            return displays.map { OverlayPlan(display: $0, cutout: nil, hidden: true) }
        }

        guard let focusedWindow else {
            return displays.map { OverlayPlan(display: $0, cutout: nil, hidden: false) }
        }

        let focusedDisplayID = displayIdentifier(for: focusedWindow.frame, in: displays)

        return displays.map { display in
            let cutout: CGRect?
            if display.identifier == focusedDisplayID {
                cutout = focusedWindow.frame.insetBy(dx: -style.cutoutInset, dy: -style.cutoutInset)
            } else {
                cutout = nil
            }

            return OverlayPlan(display: display, cutout: cutout, hidden: false)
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
