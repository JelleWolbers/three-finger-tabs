import os

// Device callbacks and the main run loop can overlap. Keep the lock across
// one state transition only, never across framework calls or shortcut posts.
final class GestureRouter: Sendable {
    private let tracks = OSAllocatedUnfairLock(initialState: [UInt: Gesture]())

    func reset(devices: [UInt]) {
        tracks.withLock { state in
            state.removeAll(keepingCapacity: true)
            for device in devices { state[device] = Gesture() }
        }
    }

    func touch(
        device: UInt, fingers: Int, x: Float, y: Float, at now: Double, threshold: Float
    ) -> Direction? {
        tracks.withLock { state in
            // A late frame from a stopped device must not recreate its state.
            state[device]?.touch(fingers, x: x, y: y, at: now, threshold: threshold)
        }
    }

    func suppress(began: Bool, momentum: Momentum, at now: Double) -> Bool {
        tracks.withLock { state in
            // Wheel events do not reliably identify the source trackpad.
            if state.values.contains(where: { $0.prefersNativeScroll(at: now) }) { return false }
            for device in Array(state.keys) {
                let blocked = state[device]?.suppress(
                    continuous: true, began: began, momentum: momentum, at: now
                )
                if blocked == true { return true }
            }
            return false
        }
    }
}
