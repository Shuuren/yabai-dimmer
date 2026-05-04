import AppKit
@preconcurrency import ApplicationServices
import CoreGraphics
import Foundation

@MainActor
public final class AccessibilityService {
    public private(set) var isTrusted: Bool = AXIsProcessTrusted()
    public var onFocusedWindowChange: ((FocusedWindowSnapshot?) -> Void)?
    public var onPermissionChange: ((Bool) -> Void)?

    private let log: AppLogger
    private var workspaceObservers: [NSObjectProtocol] = []
    private var observer: AXObserver?
    private var observedPID: pid_t?
    private var observedWindow: AXUIElement?

    public init(logRouter: LogRouter = .shared) {
        self.log = AppLogger.make(category: "accessibility", router: logRouter)
    }

    public func start() {
        refreshPermissionStatus()

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        workspaceObservers.append(
            workspaceCenter.addObserver(
                forName: NSWorkspace.didActivateApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshNow(source: "workspace_activate")
                }
            }
        )
        workspaceObservers.append(
            workspaceCenter.addObserver(
                forName: NSWorkspace.activeSpaceDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshNow(source: "space_changed")
                }
            }
        )

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshNow(source: "display_changed")
            }
        }

        refreshNow(source: "startup")
    }

    @discardableResult
    public func requestPermissionPrompt() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true] as CFDictionary
        let granted = AXIsProcessTrustedWithOptions(options)
        refreshPermissionStatus()
        return granted
    }

    public func refreshNow(source: String) {
        refreshPermissionStatus()
        guard isTrusted else {
            onFocusedWindowChange?(nil)
            return
        }

        do {
            let snapshot = try currentFocusedWindowSnapshot()
            installObserverIfNeeded(pid: snapshot.pid)
            observeWindowElementIfNeeded(snapshot.pid)
            onFocusedWindowChange?(snapshot)
            log.trace("Resolved focused window", metadata: [
                "source": source,
                "bundleID": snapshot.bundleID,
                "pid": String(snapshot.pid)
            ])
        } catch {
            onFocusedWindowChange?(nil)
            log.warning("Unable to resolve focused window", metadata: [
                "source": source,
                "error": error.localizedDescription
            ])
        }
    }

    private func refreshPermissionStatus() {
        let status = AXIsProcessTrusted()
        guard status != isTrusted else { return }
        isTrusted = status
        onPermissionChange?(status)
    }

    private func currentFocusedWindowSnapshot() throws -> FocusedWindowSnapshot {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            throw AccessibilityError.missingFocusedApplication
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        guard let windowElement = try copyAttribute(.focusedWindow, from: appElement) else {
            throw AccessibilityError.missingFocusedWindow
        }

        let axFocusedWindow = try windowSnapshot(from: windowElement)
        let axWindows = windowsIncludingFocusedWindow(
            axFocusedWindow,
            appWindows: try visibleApplicationWindows(from: appElement)
        )
        let appWindows = WindowServerGeometryResolver.applyWindowServerFrames(
            to: axWindows,
            pid: app.processIdentifier,
            windowServerWindows: windowServerWindows(for: app.processIdentifier)
        )
        guard !appWindows.isEmpty else {
            throw AccessibilityError.missingFocusedWindow
        }
        guard let focusedWindow = WindowServerGeometryResolver.bestMatchingWindow(
            for: axFocusedWindow,
            in: appWindows
        ) else {
            throw AccessibilityError.missingFocusedWindow
        }
        let preferredWindow = FocusedWindowSelector.select(focusedWindow: focusedWindow, appWindows: appWindows)
        return FocusedWindowSnapshot(
            id: preferredWindow.id,
            pid: app.processIdentifier,
            bundleID: app.bundleIdentifier ?? "unknown.bundle",
            appName: app.localizedName ?? "Unknown",
            frame: preferredWindow.frame,
            title: preferredWindow.title,
            role: preferredWindow.role,
            subrole: preferredWindow.subrole,
            layer: preferredWindow.layer,
            appWindows: appWindows,
            zOrderIndex: preferredWindow.zOrderIndex
        )
    }

    private func installObserverIfNeeded(pid: pid_t) {
        guard observedPID != pid else { return }

        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        }

        observedPID = pid
        let callback: AXObserverCallback = { _, _, notification, context in
            let service = Unmanaged<AccessibilityService>.fromOpaque(context!).takeUnretainedValue()
            service.handle(notification: notification as String)
        }

        var createdObserver: AXObserver?
        let result = AXObserverCreate(pid, callback, &createdObserver)

        guard result == .success, let createdObserver else {
            log.warning("Unable to create AX observer", metadata: ["pid": String(pid), "result": String(result.rawValue)])
            return
        }

        observer = createdObserver
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(createdObserver), .defaultMode)

        let appElement = AXUIElementCreateApplication(pid)
        let context = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        AXObserverAddNotification(createdObserver, appElement, kAXFocusedWindowChangedNotification as CFString, context)
        AXObserverAddNotification(createdObserver, appElement, kAXMainWindowChangedNotification as CFString, context)
        log.info("Installed AX observer", metadata: ["pid": String(pid)])
    }

    private func observeWindowElementIfNeeded(_ pid: pid_t) {
        guard let observer else { return }
        let appElement = AXUIElementCreateApplication(pid)
        guard let windowElement = try? copyAttribute(.focusedWindow, from: appElement) else {
            observedWindow = nil
            return
        }

        guard observedWindow.map({ CFEqual($0, windowElement) }) != true else {
            return
        }

        observedWindow = windowElement
        let context = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        AXObserverAddNotification(observer, windowElement, kAXMovedNotification as CFString, context)
        AXObserverAddNotification(observer, windowElement, kAXResizedNotification as CFString, context)
        AXObserverAddNotification(observer, windowElement, kAXUIElementDestroyedNotification as CFString, context)
    }

    private func handle(notification: String) {
        refreshNow(source: notification)
    }

    private func copyAttribute(_ attribute: AXAttribute, from element: AXUIElement) throws -> AXUIElement? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute.rawValue as CFString, &value)
        guard result == .success else {
            throw AccessibilityError.attributeFailure("\(attribute.rawValue): \(result.rawValue)")
        }
        guard let value else { return nil }
        return (value as! AXUIElement)
    }

    private func frame(of element: AXUIElement) throws -> CGRect {
        let position = try pointAttribute(.position, from: element)
        let size = try sizeAttribute(.size, from: element)
        return CGRect(origin: position, size: size)
    }

    private func windowSnapshot(from element: AXUIElement) throws -> WindowSnapshot {
        let frame = try frame(of: element)
        let windowID = intAttribute(named: .windowNumber, from: element)
        let role = stringAttribute(named: .role, from: element)
        let subrole = stringAttribute(named: .subrole, from: element)
        let title = stringAttribute(named: .title, from: element)
        let cgInfo = windowID.flatMap(windowInfo(for:))

        return WindowSnapshot(
            id: windowID,
            frame: frame,
            title: title,
            role: role,
            subrole: subrole,
            layer: cgInfo?.layer,
            isOnScreen: cgInfo?.isOnScreen ?? true
        )
    }

    private func visibleApplicationWindows(from appElement: AXUIElement) throws -> [WindowSnapshot] {
        guard let windowsArray = try copyArrayAttribute(.windows, from: appElement) else {
            return []
        }

        let windows = windowsArray.compactMap { element -> WindowSnapshot? in
            do {
                return try windowSnapshot(from: element)
            } catch {
                return nil
            }
        }

        let filtered = windows.filter { window in
            guard window.isOnScreen else { return false }
            guard !window.frame.isEmpty, !window.frame.isNull else { return false }
            if let layer = window.layer, layer != 0 {
                return false
            }
            return true
        }

        return filtered.sorted { lhs, rhs in
            if lhs.area == rhs.area {
                return lhs.frame.minY < rhs.frame.minY
            }
            return lhs.area > rhs.area
        }
    }

    private func windowsIncludingFocusedWindow(
        _ focusedWindow: WindowSnapshot,
        appWindows: [WindowSnapshot]
    ) -> [WindowSnapshot] {
        guard focusedWindow.isOnScreen, !focusedWindow.frame.isEmpty, !focusedWindow.frame.isNull else {
            return appWindows
        }

        let alreadyIncluded = appWindows.contains { $0.representsSameWindow(as: focusedWindow) }
        guard !alreadyIncluded else {
            return appWindows
        }

        return ([focusedWindow] + appWindows).sorted { lhs, rhs in
            if lhs.area == rhs.area {
                return lhs.frame.minY < rhs.frame.minY
            }
            return lhs.area > rhs.area
        }
    }

    private func pointAttribute(_ attribute: AXAttribute, from element: AXUIElement) throws -> CGPoint {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute.rawValue as CFString, &value)
        guard result == .success, let value else {
            throw AccessibilityError.attributeFailure("\(attribute.rawValue): \(result.rawValue)")
        }
        var point = CGPoint.zero
        AXValueGetValue(value as! AXValue, .cgPoint, &point)
        return point
    }

    private func sizeAttribute(_ attribute: AXAttribute, from element: AXUIElement) throws -> CGSize {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute.rawValue as CFString, &value)
        guard result == .success, let value else {
            throw AccessibilityError.attributeFailure("\(attribute.rawValue): \(result.rawValue)")
        }
        var size = CGSize.zero
        AXValueGetValue(value as! AXValue, .cgSize, &size)
        return size
    }

    private func stringAttribute(named attribute: AXAttribute, from element: AXUIElement) -> String? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute.rawValue as CFString, &value)
        guard result == .success else {
            return nil
        }
        return value as? String
    }

    private func intAttribute(named attribute: AXAttribute, from element: AXUIElement) -> Int? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute.rawValue as CFString, &value)
        guard result == .success else {
            return nil
        }

        if let number = value as? NSNumber {
            return number.intValue
        }
        return nil
    }

    private func copyArrayAttribute(_ attribute: AXAttribute, from element: AXUIElement) throws -> [AXUIElement]? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute.rawValue as CFString, &value)
        guard result == .success else {
            throw AccessibilityError.attributeFailure("\(attribute.rawValue): \(result.rawValue)")
        }
        return value as? [AXUIElement]
    }

    private func windowInfo(for windowID: Int) -> (layer: Int, isOnScreen: Bool)? {
        guard
            let infoList = CGWindowListCopyWindowInfo([.optionIncludingWindow], CGWindowID(windowID)) as? [[String: Any]],
            let info = infoList.first
        else {
            return nil
        }

        let layer = (info[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0
        let isOnScreen = (info[kCGWindowIsOnscreen as String] as? NSNumber)?.boolValue ?? true
        return (layer: layer, isOnScreen: isOnScreen)
    }

    private func windowServerWindows(for pid: pid_t) -> [WindowServerWindowSnapshot] {
        guard let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        return infoList.enumerated().compactMap { index, info in
            guard
                (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid,
                let id = (info[kCGWindowNumber as String] as? NSNumber)?.intValue,
                let boundsDictionary = info[kCGWindowBounds as String] as? [String: Any]
            else {
                return nil
            }

            var bounds = CGRect.zero
            guard CGRectMakeWithDictionaryRepresentation(boundsDictionary as CFDictionary, &bounds) else {
                return nil
            }

            return WindowServerWindowSnapshot(
                id: id,
                pid: Int32(pid),
                frame: bounds,
                title: info[kCGWindowName as String] as? String,
                layer: (info[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0,
                alpha: (info[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1,
                isOnScreen: (info[kCGWindowIsOnscreen as String] as? NSNumber)?.boolValue ?? true,
                zOrderIndex: index
            )
        }
    }
}

private enum AXAttribute: String {
    case focusedWindow = "AXFocusedWindow"
    case windows = "AXWindows"
    case position = "AXPosition"
    case size = "AXSize"
    case title = "AXTitle"
    case role = "AXRole"
    case subrole = "AXSubrole"
    case windowNumber = "AXWindowNumber"
}
