import Foundation

@MainActor
func testDevices() {
    // Use ordinary objects as inert device handles. No private framework,
    // keyboard events, Accessibility prompts or launch agents are involved.
    let first = NSObject()
    let second = NSObject()
    let firstID = UInt(bitPattern: Unmanaged.passUnretained(first).toOpaque())
    let secondID = UInt(bitPattern: Unmanaged.passUnretained(second).toOpaque())
    let router = GestureRouter()
    var started: [UInt] = []
    var stopped: [UInt] = []
    weak var owner: AnyObject?
    let session = DeviceSession(
        router: router,
        start: { started.append(UInt(bitPattern: $0)) },
        stop: { device in
            precondition(owner != nil, "Released device list before stopping devices")
            stopped.append(UInt(bitPattern: device))
        }
    )

    func touch(_ id: UInt, _ fingers: Int, _ time: Double, y: Float = 0) -> Direction? {
        router.touch(device: id, fingers: fingers, x: 0, y: y, at: time, threshold: 0.08)
    }
    func blocked(_ time: Double) -> Bool {
        router.suppress(began: false, momentum: .none, at: time)
    }
    func discover(_ objects: [NSObject]) -> CFArray {
        let list = objects as CFArray
        owner = list
        return list
    }

    let count = session.restart { discover([first, second]) }
    precondition(count == 2 && started == [firstID, secondID])
    precondition(touch(firstID, 3, 0) == nil && blocked(0))
    precondition(touch(secondID, 2, 0.001) == nil && !blocked(0.002))
    precondition(touch(secondID, 4, 0.005) == nil && !blocked(0.006))
    precondition(touch(secondID, 0, 0.007) == nil && blocked(0.008))

    // Simulate wake during a pending close. The surviving device must start
    // fresh, and a delayed frame from the removed one must be ignored.
    precondition(touch(firstID, 3, 0.01, y: -0.2) == nil)
    let remaining = session.restart {
        precondition(stopped == [firstID, secondID])
        precondition(owner == nil, "Old device list retained across wake")
        return discover([first])
    }
    precondition(remaining == 1 && started == [firstID, secondID, firstID])
    precondition(touch(firstID, 0, 0.02) == nil)
    precondition(touch(secondID, 3, 0.03) == nil && !blocked(0.04))
    precondition(touch(secondID, 3, 0.1, y: -0.2) == nil)
    precondition(touch(firstID, 3, 0.2) == nil)
    precondition(touch(firstID, 3, 0.3, y: 0.2) == .up)
    session.stopAll()
    session.stopAll()
    precondition(stopped == started && owner == nil && !blocked(0.31))
    print("Device ownership, wake reset and multiple trackpad checks passed.")
}
