import AppKit

/// A vertical glass capsule that appears on the side of the screen matching the trackpad
/// edge being used. It fills bottom-up like a liquid, so it moves with the finger.
final class HUD {
    enum Side { case left, right }

    private static let size = NSSize(width: 64, height: 220)
    private static let screenInset: CGFloat = 20
    private static let slideDistance: CGFloat = 18

    private let panel: NSPanel
    private let content = NSView()
    private let fill = CALayer()
    private let icon = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private var currentSymbol = ""
    private var hideWork: DispatchWorkItem?
    private var shownOn: (side: Side, screen: NSScreen)?

    init() {
        let bounds = NSRect(origin: .zero, size: Self.size)
        panel = NSPanel(contentRect: bounds, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        content.frame = bounds
        content.wantsLayer = true
        content.layer?.cornerRadius = Self.size.width / 2
        content.layer?.cornerCurve = .continuous
        content.layer?.masksToBounds = true

        fill.backgroundColor = NSColor.white.withAlphaComponent(0.92).cgColor
        fill.anchorPoint = .zero
        fill.frame = NSRect(x: 0, y: 0, width: bounds.width, height: 0)
        content.layer?.addSublayer(fill)

        icon.frame = NSRect(x: (bounds.width - 28) / 2, y: 18, width: 28, height: 28)
        icon.symbolConfiguration = .init(pointSize: 18, weight: .semibold)
        content.addSubview(icon)

        label.frame = NSRect(x: 0, y: bounds.height - 36, width: bounds.width, height: 18)
        label.alignment = .center
        label.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        content.addSubview(label)

        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView(frame: bounds)
            glass.cornerRadius = Self.size.width / 2
            glass.contentView = content
            panel.contentView = glass
        } else {
            let blur = NSVisualEffectView(frame: bounds)
            blur.material = .hudWindow
            blur.blendingMode = .behindWindow
            blur.state = .active
            blur.wantsLayer = true
            blur.layer?.cornerRadius = Self.size.width / 2
            blur.layer?.masksToBounds = true
            blur.addSubview(content)
            panel.contentView = blur
        }
    }

    func show(symbol: String, level: Float?, text: String, side: Side) {
        let clamped = CGFloat(min(max(level ?? 0, 0), 1))
        let fillHeight = Self.size.height * clamped

        setSymbol(symbol)
        label.stringValue = text
        // Glyphs sit on the glass or under the white fill; flip their colour to stay legible.
        icon.contentTintColor = fillHeight > icon.frame.midY ? .black.withAlphaComponent(0.75) : .white
        label.textColor = fillHeight > label.frame.midY ? .black.withAlphaComponent(0.75) : .white

        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main!
        let appearing = shownOn.map { $0.side != side || $0.screen != screen } ?? true

        CATransaction.begin()
        CATransaction.setDisableActions(appearing)
        CATransaction.setAnimationDuration(0.12)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
        fill.frame.size.height = fillHeight
        CATransaction.commit()

        if appearing { slideIn(on: screen, side: side) }
        shownOn = (side, screen)
        scheduleHide()
    }

    private func setSymbol(_ name: String) {
        guard name != currentSymbol, let image = NSImage(systemSymbolName: name, accessibilityDescription: nil) else { return }
        if #available(macOS 14.0, *), !currentSymbol.isEmpty {
            icon.setSymbolImage(image, contentTransition: .replace)
        } else {
            icon.image = image
        }
        currentSymbol = name
    }

    private func restingFrame(on screen: NSScreen, side: Side) -> NSRect {
        let area = screen.visibleFrame
        let x = side == .right ? area.maxX - Self.size.width - Self.screenInset : area.minX + Self.screenInset
        return NSRect(x: x, y: area.midY - Self.size.height / 2, width: Self.size.width, height: Self.size.height)
    }

    private func offscreenFrame(on screen: NSScreen, side: Side) -> NSRect {
        restingFrame(on: screen, side: side).offsetBy(dx: side == .right ? Self.slideDistance : -Self.slideDistance, dy: 0)
    }

    private func slideIn(on screen: NSScreen, side: Side) {
        panel.setFrame(offscreenFrame(on: screen, side: side), display: false)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1.0)
            panel.animator().setFrame(restingFrame(on: screen, side: side), display: true)
            panel.animator().alphaValue = 1
        }
    }

    private func scheduleHide() {
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.slideOut() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1, execute: work)
    }

    private func slideOut() {
        guard let (side, screen) = shownOn else { return }
        shownOn = nil
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.28
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(offscreenFrame(on: screen, side: side), display: true)
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            guard let self, self.shownOn == nil else { return }
            self.panel.orderOut(nil)
        }
    }
}
