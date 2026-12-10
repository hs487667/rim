import Testing
@testable import RimCore

struct GestureTrackerTests {
    private func t(_ x: Float, _ y: Float, id: Int32 = 1) -> [Touch] { [Touch(id: id, x: x, y: y)] }

    private func began(_ events: [GestureEvent]) -> Bool {
        events.contains { if case .began = $0 { return true } else { return false } }
    }

    private func totalDelta(_ events: [GestureEvent]) -> Float {
        events.reduce(0) { sum, e in
            if case .changed(_, let d) = e { return sum + d }
            return sum
        }
    }

    @Test func testRightEdgeSlideUpProducesFullSequence() {
        let g = GestureTracker()
        var events: [GestureEvent] = []
        events += g.process(t(0.97, 0.30), time: 0)
        for (i, y) in stride(from: Float(0.32), through: 0.70, by: 0.02).enumerated() {
            events += g.process(t(0.97, y), time: Double(i + 1) * 0.016)
        }
        events += g.process([], time: 1)

        #expect(events.first == .armed(.right))
        #expect(began(events))
        #expect(abs(totalDelta(events) - 0.40) < 0.001)
        #expect(events.last == .ended(.right))
    }

    @Test func testLeftEdgeSlideDownIsNegative() {
        let g = GestureTracker()
        var events = g.process(t(0.02, 0.8), time: 0)
        events += g.process(t(0.02, 0.7), time: 0.05)
        events += g.process(t(0.03, 0.5), time: 0.1)
        #expect(events.contains(.began(.left)))
        #expect(abs(totalDelta(events) - -0.3) < 0.001)
    }

    @Test func testTouchInMiddleIsIgnored() {
        let g = GestureTracker()
        var events = g.process(t(0.5, 0.3), time: 0)
        events += g.process(t(0.5, 0.8), time: 0.1)
        events += g.process([], time: 0.2)
        #expect(events == [])
    }

    @Test func testHorizontalMoveFromEdgeIsCursorMovement() {
        let g = GestureTracker()
        _ = g.process(t(0.97, 0.5), time: 0)
        var events = g.process(t(0.90, 0.51), time: 0.05)
        events += g.process(t(0.80, 0.60), time: 0.1)
        events += g.process(t(0.70, 0.80), time: 0.15)
        #expect(!began(events))
    }

    @Test func testSecondFingerEndsSlide() {
        let g = GestureTracker()
        _ = g.process(t(0.97, 0.3), time: 0)
        _ = g.process(t(0.97, 0.4), time: 0.05)
        #expect(g.isSliding)
        let events = g.process([Touch(id: 1, x: 0.97, y: 0.45), Touch(id: 2, x: 0.5, y: 0.5)], time: 0.1)
        #expect(events == [.ended(.right)])
        #expect(g.process(t(0.97, 0.6), time: 0.15) == [], "stays ignored until every finger lifts")
    }

    @Test func testDisabledEdgeDoesNotArm() {
        let g = GestureTracker()
        g.enabledEdges = [.right]
        #expect(g.process(t(0.02, 0.5), time: 0) == [])
    }

    @Test func testDoubleTapTopCorner() {
        let g = GestureTracker()
        _ = g.process(t(0.97, 0.92), time: 0)
        #expect(g.process([], time: 0.08) == [])
        _ = g.process(t(0.97, 0.92, id: 2), time: 0.2)
        #expect(g.process([], time: 0.28) == [.cornerDoubleTap(.right)])
    }

    @Test func testSlowSecondTapIsNotDoubleTap() {
        let g = GestureTracker()
        _ = g.process(t(0.97, 0.92), time: 0)
        _ = g.process([], time: 0.08)
        _ = g.process(t(0.97, 0.92, id: 2), time: 1.0)
        #expect(g.process([], time: 1.08) == [])
    }

    @Test func testPressModeIgnoresUnpressedSlide() {
        let g = GestureTracker()
        g.requirePress = true
        var events = g.process(t(0.97, 0.3), time: 0)
        events += g.process(t(0.97, 0.5), time: 0.05)
        events += g.process(t(0.97, 0.7), time: 0.1)
        #expect(!began(events))
        #expect(g.isArmed)
    }

    @Test func testPressAndDragSlidesFromPressPoint() {
        let g = GestureTracker()
        g.requirePress = true
        _ = g.process(t(0.97, 0.3), time: 0)
        _ = g.process(t(0.97, 0.4), time: 0.05)  // moved before pressing: not counted
        var events = g.setPressed(true)
        events += g.process(t(0.97, 0.42), time: 0.1)
        events += g.process(t(0.97, 0.60), time: 0.15)
        #expect(events.first == .began(.right))
        #expect(abs(totalDelta(events) - 0.20) < 0.001)
        #expect(g.setPressed(false) == [.ended(.right)])
        #expect(g.process(t(0.97, 0.8), time: 0.2) == [], "no slide after release until the finger lifts")
    }

    @Test func testPressAllowsDiagonalDrag() {
        let g = GestureTracker()
        g.requirePress = true
        _ = g.process(t(0.97, 0.3), time: 0)
        _ = g.setPressed(true)
        let events = g.process(t(0.88, 0.35), time: 0.05)
        #expect(began(events))
    }

    @Test func testUnpressedHorizontalMoveCancelsInPressMode() {
        let g = GestureTracker()
        g.requirePress = true
        _ = g.process(t(0.97, 0.5), time: 0)
        _ = g.process(t(0.85, 0.5), time: 0.05)
        #expect(!g.isArmed)
        _ = g.setPressed(true)
        #expect(!began(g.process(t(0.85, 0.7), time: 0.1)))
    }

    @Test func testDoubleTapLowOnEdgeIsNotCorner() {
        let g = GestureTracker()
        _ = g.process(t(0.97, 0.4), time: 0)
        _ = g.process([], time: 0.08)
        _ = g.process(t(0.97, 0.4, id: 2), time: 0.2)
        #expect(g.process([], time: 0.28) == [])
    }
}
