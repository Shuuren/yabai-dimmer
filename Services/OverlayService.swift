import AppKit
import Foundation
import QuartzCore

@MainActor
public final class OverlayService {
    private let log: AppLogger
    private var panels: [String: OverlayPanel] = [:]
    private var retryCounts: [String: Int] = [:]

    public init(logRouter: LogRouter = .shared) {
        self.log = AppLogger.make(category: "overlay", router: logRouter)
    }

    public func apply(plans: [OverlayPlan], style: OverlayStyle, animated: Bool) {
        let screensByIdentifier = Dictionary(uniqueKeysWithValues: NSScreen.screens.compactMap { screen in
            screen.displaySnapshot.map { ($0.identifier, screen) }
        })

        let validIDs = Set(plans.map(\.display.identifier))
        for (identifier, panel) in panels where !validIDs.contains(identifier) {
            panel.close()
            panels[identifier] = nil
            retryCounts[identifier] = nil
        }

        for plan in plans {
            guard let screen = screensByIdentifier[plan.display.identifier] else {
                scheduleRetry(for: plan.display.identifier)
                continue
            }

            let panel = panel(for: plan.display.identifier, screen: screen)
            panel.apply(plan: plan, style: style, animated: animated)
        }
    }

    public func hideAll(animated: Bool = true) {
        for panel in panels.values {
            panel.hide(animated: animated)
        }
    }

    private func panel(for identifier: String, screen: NSScreen) -> OverlayPanel {
        if let panel = panels[identifier] {
            panel.updateScreen(screen)
            return panel
        }

        let panel = OverlayPanel(screen: screen)
        panels[identifier] = panel
        retryCounts[identifier] = nil
        log.info("Created overlay panel", metadata: ["displayID": identifier])
        return panel
    }

    private func scheduleRetry(for identifier: String) {
        let count = min((retryCounts[identifier] ?? 0) + 1, 5)
        retryCounts[identifier] = count
        let delay = pow(2.0, Double(count - 1)) * 0.25
        log.warning("Missing screen for overlay plan", metadata: ["displayID": identifier, "retrySeconds": String(delay)])

        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.retryCounts[identifier] = nil
        }
    }
}

@MainActor
final class OverlayPanel: NSPanel {
    private let overlayView = OverlayView(frame: .zero)

    init(screen: NSScreen) {
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isReleasedWhenClosed = false
        level = OverlayWindowLevel.dimming
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        ignoresMouseEvents = true
        isOpaque = false
        hasShadow = false
        backgroundColor = .clear
        contentView = overlayView
        setFrame(screen.frame, display: true)
        alphaValue = 0
        orderFrontRegardless()
    }

    func updateScreen(_ screen: NSScreen) {
        setFrame(screen.frame, display: true)
        overlayView.frame = CGRect(origin: .zero, size: screen.frame.size)
    }

    func apply(plan: OverlayPlan, style: OverlayStyle, animated: Bool) {
        overlayView.frame = CGRect(origin: .zero, size: plan.display.frame.size)
        overlayView.overlayStyle = style
        overlayView.displayFrame = plan.display.frame
        overlayView.visibleFrame = plan.display.visibleFrame
        overlayView.cutouts = plan.relativeWindowID == nil ? plan.cutouts : []

        if plan.hidden {
            hide(animated: animated)
        } else {
            configureLevel(relativeWindowID: plan.relativeWindowID)
            place(relativeWindowID: plan.relativeWindowID)
            show(opacity: style.opacity, animated: animated, durationMs: style.animationDurationMs)
        }
    }

    func hide(animated: Bool) {
        animateAlpha(to: 0, animated: animated, durationMs: 80)
    }

    private func show(opacity: Double, animated: Bool, durationMs: Int) {
        animateAlpha(to: opacity, animated: animated, durationMs: durationMs)
    }

    private func configureLevel(relativeWindowID: Int?) {
        level = relativeWindowID == nil ? OverlayWindowLevel.dimming : .normal
    }

    private func place(relativeWindowID: Int?) {
        guard let relativeWindowID else {
            orderFrontRegardless()
            return
        }

        order(.below, relativeTo: relativeWindowID)
    }

    private func animateAlpha(to value: Double, animated: Bool, durationMs: Int) {
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = Double(durationMs) / 1000
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                animator().alphaValue = value
            } completionHandler: { [weak self] in
                guard let self, value == 0 else { return }
                Task { @MainActor in
                    self.orderOut(nil)
                }
            }
        } else {
            alphaValue = value
            if value == 0 {
                orderOut(nil)
            }
        }
    }
}

@MainActor
final class OverlayView: NSView {
    var overlayStyle: OverlayStyle = .defaultStyle {
        didSet { needsDisplay = true }
    }

    var displayFrame: CGRect = .zero {
        didSet { needsDisplay = true }
    }

    var visibleFrame: CGRect = .zero {
        didSet { needsDisplay = true }
    }

    var cutouts: [CGRect] = [] {
        didSet { needsDisplay = true }
    }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let color = NSColor(hex: overlayStyle.dimColorHex) else {
            return
        }

        let dimRect = GeometryPlanner.displayLocalVisibleRect(for: visibleFrame, in: displayFrame)
        color.setFill()
        NSBezierPath(rect: dimRect).fill()

        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        context.setBlendMode(.clear)

        for cutout in cutouts {
            let localRect = GeometryPlanner
                .displayLocalRect(for: cutout, in: displayFrame)
                .intersection(dimRect)

            if !localRect.isNull, !localRect.isEmpty {
                let rounded = NSBezierPath(
                    roundedRect: localRect,
                    xRadius: overlayStyle.cutoutCornerRadius,
                    yRadius: overlayStyle.cutoutCornerRadius
                )
                rounded.fill()
            }
        }
        context.restoreGState()
    }
}

extension NSScreen {
    var displaySnapshot: DisplaySnapshot? {
        guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return nil
        }

        return DisplaySnapshot(
            identifier: number.stringValue,
            frame: frame,
            visibleFrame: visibleFrame
        )
    }
}

private extension NSColor {
    convenience init?(hex: String) {
        var value = hex
        if value.hasPrefix("#") {
            value.removeFirst()
        }

        guard value.count == 6 || value.count == 8 else { return nil }
        var raw: UInt64 = 0
        guard Scanner(string: value).scanHexInt64(&raw) else { return nil }

        let red: CGFloat
        let green: CGFloat
        let blue: CGFloat
        let alpha: CGFloat

        if value.count == 8 {
            red = CGFloat((raw & 0xFF000000) >> 24) / 255
            green = CGFloat((raw & 0x00FF0000) >> 16) / 255
            blue = CGFloat((raw & 0x0000FF00) >> 8) / 255
            alpha = CGFloat(raw & 0x000000FF) / 255
        } else {
            red = CGFloat((raw & 0xFF0000) >> 16) / 255
            green = CGFloat((raw & 0x00FF00) >> 8) / 255
            blue = CGFloat(raw & 0x0000FF) / 255
            alpha = 1
        }

        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
}
