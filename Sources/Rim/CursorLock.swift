import AppKit

/// Keeps the pointer still while a finger slides along an edge, and lets the app claim
/// trackpad clicks. Both need an event tap (Accessibility permission); warping back works without it.
final class CursorLock {
    /// Marks clicks we re-post so the tap lets them through.
    static let syntheticMarker: Int64 = 0x52494D

    /// Called for left-button down/drag/up. Return true to swallow the event.
    var clickFilter: ((CGEventType, CGEvent) -> Bool)?

    private var tap: CFMachPort?
    private var anchor: CGPoint?
    private(set) var locked = false

    var hasEventTap: Bool { tap != nil }

    @discardableResult
    func installEventTap() -> Bool {
        if tap != nil { return true }
        let types: [CGEventType] = [.mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon in
                let lock = Unmanaged<CursorLock>.fromOpaque(refcon!).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let tap = lock.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                    return Unmanaged.passUnretained(event)
                }
                if event.getIntegerValueField(.eventSourceUserData) == CursorLock.syntheticMarker {
                    return Unmanaged.passUnretained(event)
                }
                if [.leftMouseDown, .leftMouseUp, .leftMouseDragged].contains(type), lock.clickFilter?(type, event) == true {
                    return nil
                }
                return lock.locked ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        self.tap = tap
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    /// Called when a finger lands on an edge, before we know it will slide.
    func rememberPosition() {
        anchor = CGEvent(source: nil)?.location
    }

    func lock() {
        locked = true
        hold()
    }

    /// The pointer may drift a little before the slide is recognised; put it back.
    func hold() {
        guard let anchor else { return }
        CGWarpMouseCursorPosition(anchor)
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    func unlock() {
        locked = false
    }

    /// Replays a click we swallowed because it might have started a slide.
    func repostClick(at location: CGPoint, clickState: Int64) {
        for type in [CGEventType.leftMouseDown, .leftMouseUp] {
            guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: location, mouseButton: .left) else { continue }
            event.setIntegerValueField(.eventSourceUserData, value: Self.syntheticMarker)
            event.setIntegerValueField(.mouseEventClickState, value: clickState)
            event.post(tap: .cghidEventTap)
        }
    }
}
