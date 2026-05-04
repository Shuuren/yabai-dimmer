import CoreGraphics
import Foundation

public struct WindowServerWindowSnapshot: Equatable, Sendable {
    public var id: Int
    public var pid: Int32
    public var frame: CGRect
    public var title: String?
    public var layer: Int
    public var alpha: Double
    public var isOnScreen: Bool
    public var zOrderIndex: Int?

    public init(
        id: Int,
        pid: Int32,
        frame: CGRect,
        title: String? = nil,
        layer: Int,
        alpha: Double,
        isOnScreen: Bool,
        zOrderIndex: Int? = nil
    ) {
        self.id = id
        self.pid = pid
        self.frame = frame
        self.title = title
        self.layer = layer
        self.alpha = alpha
        self.isOnScreen = isOnScreen
        self.zOrderIndex = zOrderIndex
    }
}

public enum WindowServerGeometryResolver {
    public static func applyWindowServerFrames(
        to windows: [WindowSnapshot],
        pid: Int32,
        windowServerWindows: [WindowServerWindowSnapshot]
    ) -> [WindowSnapshot] {
        let candidates = windowServerWindows
            .filter { $0.pid == pid && $0.isOnScreen && $0.layer == 0 && $0.alpha > 0.05 }
        guard !candidates.isEmpty else {
            return []
        }

        var usedIDs = Set<Int>()
        var resolved: [WindowSnapshot] = []

        for window in windows {
            guard let match = bestMatch(for: window, in: candidates, excluding: usedIDs) else {
                continue
            }

            usedIDs.insert(match.id)
            var updated = window
            updated.id = match.id
            updated.title = window.title?.isEmpty == false ? window.title : match.title
            updated.layer = match.layer
            updated.isOnScreen = match.isOnScreen
            updated.zOrderIndex = match.zOrderIndex
            resolved.append(updated)
        }

        return resolved.sorted { lhs, rhs in
            if lhs.area == rhs.area {
                return lhs.frame.minY < rhs.frame.minY
            }
            return lhs.area > rhs.area
        }
    }

    public static func bestMatchingWindow(
        for window: WindowSnapshot,
        in windows: [WindowSnapshot]
    ) -> WindowSnapshot? {
        let scored = windows
            .map { ($0, overlapScore($0.frame, with: window.frame)) }
            .max { lhs, rhs in lhs.1 < rhs.1 }
        guard let scored, scored.1 > 0 else { return nil }
        return scored.0
    }

    private static func bestMatch(
        for window: WindowSnapshot,
        in candidates: [WindowServerWindowSnapshot],
        excluding usedIDs: Set<Int>
    ) -> WindowServerWindowSnapshot? {
        if let id = window.id,
           let exact = candidates.first(where: { $0.id == id && !usedIDs.contains($0.id) }) {
            return exact
        }

        let scored = candidates
            .filter { !usedIDs.contains($0.id) }
            .map { candidate -> (window: WindowServerWindowSnapshot, score: CGFloat) in
                (candidate, overlapScore(candidate.frame, with: window.frame))
            }
            .filter { $0.1 >= 0.45 }
            .max { lhs, rhs in
                if lhs.1 == rhs.1 {
                    return lhs.0.frame.area < rhs.0.frame.area
                }
                return lhs.1 < rhs.1
            }

        return scored?.window
    }

    private static func overlapScore(_ lhs: CGRect, with rhs: CGRect) -> CGFloat {
        guard !lhs.isNull, !lhs.isEmpty, !rhs.isNull, !rhs.isEmpty else { return 0 }
        let intersection = lhs.intersection(rhs)
        guard !intersection.isNull, !intersection.isEmpty else { return 0 }
        return intersection.area / min(lhs.area, rhs.area)
    }
}

private extension CGRect {
    var area: CGFloat {
        guard !isNull, !isEmpty else { return 0 }
        return width * height
    }
}
