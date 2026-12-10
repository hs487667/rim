import AppKit
import RimCore
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = Settings()
    private let hud = HUD()
    private let cursor = CursorLock()
    private var trackers: [UInt: GestureTracker] = [:]
    private var statusItem: NSStatusItem!
    private var trackpadCount: Int32 = 0
    /// Value being dragged; kept separately so small deltas aren't lost to rounding in CoreAudio.
    private var level: Float = 0
    /// A trackpad click we swallowed because the finger was on an edge.
    private var heldClick: (tracker: GestureTracker, clickState: Int64, slid: Bool)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = Self.menuBarIcon()
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        trackpadCount = TouchSource.start { [weak self] frame in self?.handle(frame) }
        cursor.clickFilter = { [weak self] type, event in self?.filterClick(type, event) ?? false }

        if !AXIsProcessTrusted() {
            let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        }
        // Accessibility may be granted later; keep trying until the tap installs.
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
            guard let self else { return timer.invalidate() }
            if AXIsProcessTrusted(), self.cursor.installEventTap() { timer.invalidate() }
        }.fire()
    }

    /// Trackpad outline with a short left rail and a tall right rail, matching the app icon.
    private static func menuBarIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 16), flipped: false) { _ in
            let pad = NSBezierPath(roundedRect: NSRect(x: 1.5, y: 2.5, width: 17, height: 11), xRadius: 2.5, yRadius: 2.5)
            pad.lineWidth = 1.4
            NSColor.black.setStroke()
            pad.stroke()
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 4, y: 5, width: 1.8, height: 3.2), xRadius: 0.9, yRadius: 0.9).fill()
            NSBezierPath(roundedRect: NSRect(x: 14.2, y: 5, width: 1.8, height: 6), xRadius: 0.9, yRadius: 0.9).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Rim"
        return image
    }

    // MARK: Gestures

    private func action(for edge: Edge) -> EdgeAction {
        edge == .left ? settings.leftEdge : settings.rightEdge
    }

    private func tracker(for device: UInt) -> GestureTracker {
        if let t = trackers[device] { return t }
        let t = GestureTracker()
        trackers[device] = t
        return t
    }

    private func handle(_ frame: TouchSource.Frame) {
        guard settings.enabled else { return }
        let tracker = tracker(for: frame.device)
        tracker.edgeWidth = settings.edgeWidth
        tracker.requirePress = settings.requirePress && cursor.hasEventTap
        tracker.enabledEdges = Set([Edge.left, .right].filter { action(for: $0) != .off })
        apply(tracker.process(frame.touches, time: frame.time))
    }

    /// Press mode: a click while a finger rests on an edge is held back. Dragging turns it into
    /// a slide; releasing without dragging replays it as an ordinary click.
    private func filterClick(_ type: CGEventType, _ event: CGEvent) -> Bool {
        guard settings.enabled, settings.requirePress else { return false }
        switch type {
        case .leftMouseDown:
            guard let tracker = trackers.values.first(where: \.isArmed) else { return false }
            heldClick = (tracker, event.getIntegerValueField(.mouseEventClickState), false)
            cursor.rememberPosition()
            apply(tracker.setPressed(true))
            return true
        case .leftMouseDragged:
            return heldClick != nil
        case .leftMouseUp:
            guard let held = heldClick else { return false }
            apply(held.tracker.setPressed(false))
            heldClick = nil
            if !held.slid {
                cursor.repostClick(at: event.location, clickState: held.clickState)
            }
            return true
        default:
            return false
        }
    }

    private func apply(_ events: [GestureEvent]) {
        for event in events {
            switch event {
            case .armed:
                cursor.rememberPosition()
            case .began(let edge):
                heldClick?.slid = true
                cursor.lock()
                level = current(action(for: edge)) ?? 0
            case .changed(let edge, let delta):
                cursor.hold()
                adjust(action(for: edge), on: edge, by: delta * settings.sensitivity)
            case .ended:
                cursor.unlock()
            case .cornerDoubleTap(let edge):
                if settings.cornerMute, action(for: edge) == .volume { toggleMute(on: edge) }
            }
        }
    }

    private func current(_ action: EdgeAction) -> Float? {
        switch action {
        case .volume: Volume.get()
        case .brightness: Brightness.get()
        case .off: nil
        }
    }

    private func side(_ edge: Edge) -> HUD.Side { edge == .left ? .left : .right }

    private func adjust(_ action: EdgeAction, on edge: Edge, by delta: Float) {
        let old = level
        level = min(max(level + delta, 0), 1)
        let percent = "\(Int((level * 100).rounded()))%"

        switch action {
        case .volume:
            guard Volume.set(level) else {
                hud.show(symbol: "speaker.slash.fill", level: nil, text: "Fixed", side: side(edge))
                return
            }
            hud.show(symbol: volumeSymbol(level, muted: level == 0), level: level, text: percent, side: side(edge))
        case .brightness:
            guard Brightness.set(level) else {
                hud.show(symbol: "sun.max.trianglebadge.exclamationmark", level: nil, text: "N/A", side: side(edge))
                return
            }
            hud.show(symbol: level < 0.5 ? "sun.min.fill" : "sun.max.fill", level: level, text: percent, side: side(edge))
        case .off:
            return
        }

        if settings.haptics, crossedStep(from: old, to: level) {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    /// Tick every 10%, and at both ends.
    private func crossedStep(from old: Float, to new: Float) -> Bool {
        guard old != new else { return false }
        if new == 0 || new == 1 { return true }
        return Int(old * 10) != Int(new * 10)
    }

    private func toggleMute(on edge: Edge) {
        let muted = !Volume.isMuted()
        guard Volume.setMuted(muted) else { return }
        let volume = Volume.get() ?? 0
        hud.show(symbol: volumeSymbol(volume, muted: muted), level: muted ? 0 : volume, text: muted ? "Muted" : "\(Int((volume * 100).rounded()))%", side: side(edge))
        if settings.haptics { NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now) }
    }

    private func volumeSymbol(_ v: Float, muted: Bool) -> String {
        if muted || v == 0 { return "speaker.slash.fill" }
        if v < 0.34 { return "speaker.wave.1.fill" }
        if v < 0.67 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        if trackpadCount <= 0 {
            menu.addItem(disabled: trackpadCount < 0 ? "Multitouch framework unavailable" : "No trackpad found")
            menu.addItem(.separator())
        }

        menu.addItem(toggle("Enabled", settings.enabled) { $0.settings.enabled.toggle() })
        menu.addItem(.separator())
        menu.addItem(submenu("Left Edge", EdgeAction.allCases.map { a in
            toggle(a.title, settings.leftEdge == a) { $0.settings.leftEdge = a }
        }))
        menu.addItem(submenu("Right Edge", EdgeAction.allCases.map { a in
            toggle(a.title, settings.rightEdge == a) { $0.settings.rightEdge = a }
        }))
        menu.addItem(submenu("Edge Width", [("Narrow", Float(0.05)), ("Normal", 0.08), ("Wide", 0.12)].map { name, w in
            toggle(name, settings.edgeWidth == w) { $0.settings.edgeWidth = w }
        }))
        menu.addItem(submenu("Sensitivity", [("Low", Float(0.8)), ("Normal", 1.2), ("High", 1.8)].map { name, s in
            toggle(name, settings.sensitivity == s) { $0.settings.sensitivity = s }
        }))
        menu.addItem(toggle("Press and Drag to Slide", settings.requirePress) { $0.settings.requirePress.toggle() })
        menu.addItem(toggle("Double-Tap Top Corner to Mute", settings.cornerMute) { $0.settings.cornerMute.toggle() })
        menu.addItem(toggle("Haptic Ticks", settings.haptics) { $0.settings.haptics.toggle() })
        menu.addItem(.separator())
        menu.addItem(toggle("Launch at Login", SMAppService.mainApp.status == .enabled) { _ in
            let service = SMAppService.mainApp
            try? service.status == .enabled ? service.unregister() : service.register()
        })
        if !cursor.hasEventTap {
            menu.addItem(action("Allow Accessibility (keeps cursor still)…") { _ in
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            })
        }
        menu.addItem(.separator())
        menu.addItem(action("Quit Rim") { _ in NSApp.terminate(nil) })
    }

    private func toggle(_ title: String, _ on: Bool, _ run: @escaping (AppDelegate) -> Void) -> NSMenuItem {
        let item = action(title, run)
        item.state = on ? .on : .off
        return item
    }

    private func action(_ title: String, _ run: @escaping (AppDelegate) -> Void) -> NSMenuItem {
        let item = ClosureMenuItem(title: title) { [weak self] in if let self { run(self) } }
        return item
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let sub = NSMenu()
        items.forEach(sub.addItem)
        item.submenu = sub
        return item
    }
}

private final class ClosureMenuItem: NSMenuItem {
    private let run: () -> Void

    init(title: String, run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) { fatalError("unused") }

    @objc private func fire() { run() }
}

private extension NSMenu {
    func addItem(disabled title: String) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        addItem(item)
    }
}
