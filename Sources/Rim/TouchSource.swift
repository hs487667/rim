import CShim
import Foundation
import RimCore

/// Bridges MultitouchSupport's background-thread callback onto the main queue.
enum TouchSource {
    struct Frame {
        var device: UInt
        var touches: [Touch]
        var states: [Int32]
        var time: Double
    }

    /// MultitouchSupport touch states: 3 = make touch, 4 = touching. Hover (1-2), break (5) and linger (6-7) are ignored.
    static let touchingStates: ClosedRange<Int32> = 3...4

    private static var handler: ((Frame) -> Void)?

    /// Returns the number of trackpads started, or -1 if the framework is unavailable.
    static func start(_ handler: @escaping (Frame) -> Void) -> Int32 {
        self.handler = handler
        return rim_mt_start { device, pointer, count, time in
            var touches: [Touch] = []
            var states: [Int32] = []
            for i in 0..<Int(count) {
                let raw = pointer![i]
                states.append(raw.state)
                if TouchSource.touchingStates.contains(raw.state) {
                    touches.append(Touch(id: raw.id, x: raw.x, y: raw.y))
                }
            }
            let frame = Frame(device: UInt(device), touches: touches, states: states, time: time)
            DispatchQueue.main.async { TouchSource.handler?(frame) }
        }
    }
}
