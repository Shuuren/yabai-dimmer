import Foundation

public enum FocusedWindowSelector {
    public static func select(
        focusedWindow: WindowSnapshot,
        appWindows: [WindowSnapshot]
    ) -> WindowSnapshot {
        if let containingMainWindow = appWindows.first(where: {
            !$0.representsSameWindow(as: focusedWindow) &&
                !$0.isLikelyAuxiliary &&
                focusedWindow.isLikelyAuxiliary(relativeTo: $0)
        }) {
            return containingMainWindow
        }

        if focusedWindow.isLikelyAuxiliary,
           let mainWindow = appWindows.first(where: { !$0.isLikelyAuxiliary }) {
            return mainWindow
        }

        return focusedWindow
    }
}
