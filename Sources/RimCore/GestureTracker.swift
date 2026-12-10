public enum Edge: Hashable, Sendable {
    case left, right
}

public struct Touch: Equatable, Sendable {
    public var id: Int32
    public var x: Float
    public var y: Float

    public init(id: Int32, x: Float, y: Float) {
        self.id = id
        self.x = x
        self.y = y
    }
}

public enum GestureEvent: Equatable, Sendable {
    /// A single finger landed on an edge; the slide may or may not follow.
    case armed(Edge)
    case began(Edge)
    /// Vertical movement since the previous event, in trackpad heights (up is positive).
    case changed(Edge, delta: Float)
    case ended(Edge)
    case cornerDoubleTap(Edge)
}

/// Turns raw trackpad frames into edge-slider events. Coordinates are normalized:
/// x 0…1 left to right, y 0…1 bottom to top.
public final class GestureTracker {
    public var enabledEdges: Set<Edge> = [.left, .right]
    public var edgeWidth: Float = 0.08
    /// Vertical travel before a touch on the edge counts as a slide.
    public var activationDistance: Float = 0.03
    /// Horizontal travel that marks the touch as normal cursor movement.
    public var cancelDistance: Float = 0.05
    public var cornerHeight: Float = 0.2
    public var tapMaxDuration: Double = 0.3
    public var tapMaxMovement: Float = 0.02
    public var doubleTapWindow: Double = 0.45
    /// When set, a slide starts only while the trackpad is physically pressed.
    public var requirePress = false
    /// Vertical travel needed once pressed; small because the press already shows intent.
    public var pressActivationDistance: Float = 0.008

    private enum Phase {
        case idle
        case candidate(edge: Edge, start: Touch, last: Touch, startTime: Double)
        case active(edge: Edge, id: Int32, lastY: Float)
        case ignored
    }

    private var phase = Phase.idle
    private var lastTap: (edge: Edge, time: Double)?
    private var pressed = false

    public init() {}

    public var isSliding: Bool {
        if case .active = phase { return true }
        return false
    }

    /// A single finger is resting on an enabled edge and could start a slide.
    public var isArmed: Bool {
        if case .candidate = phase { return true }
        return false
    }

    /// Feed physical trackpad clicks. Pressing measures the slide from the current finger position;
    /// releasing ends an active slide when `requirePress` is set.
    public func setPressed(_ down: Bool) -> [GestureEvent] {
        pressed = down
        switch phase {
        case .candidate(let edge, _, let last, let startTime) where down:
            phase = .candidate(edge: edge, start: last, last: last, startTime: startTime)
            return []
        case .active(let edge, _, _) where !down && requirePress:
            phase = .ignored
            return [.ended(edge)]
        default:
            return []
        }
    }

    public func process(_ touches: [Touch], time: Double) -> [GestureEvent] {
        if touches.isEmpty {
            defer { phase = .idle; pressed = false }
            switch phase {
            case .active(let edge, _, _):
                return [.ended(edge)]
            case .candidate(let edge, let start, let last, let startTime):
                return tap(edge: edge, start: start, last: last, startTime: startTime, now: time)
            case .idle, .ignored:
                return []
            }
        }

        if touches.count > 1 {
            // Multi-finger gestures (scrolling, swipes) are never ours.
            let events: [GestureEvent]
            if case .active(let edge, _, _) = phase { events = [.ended(edge)] } else { events = [] }
            phase = .ignored
            return events
        }

        let t = touches[0]
        switch phase {
        case .idle:
            guard let edge = edge(at: t.x) else {
                phase = .ignored
                return []
            }
            phase = .candidate(edge: edge, start: t, last: t, startTime: time)
            return [.armed(edge)]

        case .candidate(let edge, let start, _, let startTime):
            guard t.id == start.id else {
                phase = .ignored
                return []
            }
            let dx = abs(t.x - start.x)
            let dy = abs(t.y - start.y)
            if requirePress {
                if pressed, dy >= pressActivationDistance {
                    phase = .active(edge: edge, id: t.id, lastY: t.y)
                    return [.began(edge), .changed(edge, delta: t.y - start.y)]
                }
                if !pressed, dx >= cancelDistance {
                    phase = .ignored
                    return []
                }
                phase = .candidate(edge: edge, start: start, last: t, startTime: startTime)
                return []
            }
            if dy >= activationDistance && dy > dx * 1.5 {
                phase = .active(edge: edge, id: t.id, lastY: t.y)
                return [.began(edge), .changed(edge, delta: t.y - start.y)]
            }
            if dx >= cancelDistance {
                phase = .ignored
                return []
            }
            phase = .candidate(edge: edge, start: start, last: t, startTime: startTime)
            return []

        case .active(let edge, let id, let lastY):
            guard t.id == id else {
                phase = .ignored
                return [.ended(edge)]
            }
            phase = .active(edge: edge, id: id, lastY: t.y)
            return t.y == lastY ? [] : [.changed(edge, delta: t.y - lastY)]

        case .ignored:
            return []
        }
    }

    private func edge(at x: Float) -> Edge? {
        if x <= edgeWidth, enabledEdges.contains(.left) { return .left }
        if x >= 1 - edgeWidth, enabledEdges.contains(.right) { return .right }
        return nil
    }

    private func tap(edge: Edge, start: Touch, last: Touch, startTime: Double, now: Double) -> [GestureEvent] {
        let moved = max(abs(last.x - start.x), abs(last.y - start.y))
        guard now - startTime <= tapMaxDuration,
              moved <= tapMaxMovement,
              start.y >= 1 - cornerHeight else {
            lastTap = nil
            return []
        }
        if let previous = lastTap, previous.edge == edge, now - previous.time <= doubleTapWindow {
            lastTap = nil
            return [.cornerDoubleTap(edge)]
        }
        lastTap = (edge, now)
        return []
    }
}
